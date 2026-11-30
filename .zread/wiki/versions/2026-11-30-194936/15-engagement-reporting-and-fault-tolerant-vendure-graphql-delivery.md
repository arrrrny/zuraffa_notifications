Every meaningful notification interaction carries business signal: which entry the user opened, which deeplink they followed, and when. This page documents the **engagement reporting seam** of `zuraffa_notifications` — the event model, the default **Vendure GraphQL** transport, and the **fault-tolerant wrapper** that guarantees a telemetry outage can never block navigation or corrupt read state. The scope is deliberately narrow: how an interaction becomes a GraphQL mutation, how acceptance is judged, and how failures are contained and counted.

Sources: [notification_engagement_reporter.dart](lib/src/data/engagement/notification_engagement_reporter.dart#L1-L23), [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L10-L26)

## The Three-Layer Reporter Stack

Engagement delivery is built as a chain of three implementations of one one-method port, `NotificationEngagementReporter`, whose contract is `Future<bool> report(NotificationEngagementEvent event)` — the boolean meaning *the backend accepted it*. The **recording** reporter is the innermost test double, the **Vendure** reporter is the real transport, and the **fault-tolerant** reporter is the decorator the inbox actually holds. Because the seam is a single abstract method, swapping the backend or inserting observability requires no change to the inbox engine.

```mermaid
classDiagram
    class NotificationEngagementReporter {
        <<abstract>>
        +report(event) Future~bool~
    }
    class RecordingEngagementReporter {
        +events List
        +report(event) Future~bool~
    }
    class VendureEngagementReporter {
        +document String
        +inputVariable String
        +endpoint Uri
        +headers Map
        +report(event) Future~bool~
    }
    class FaultTolerantEngagementReporter {
        +failures int
        +onError Function
        +report(event) Future~bool~
    }
    class NotificationInboxService {
        +engagementFailures int
        +handleTap(interaction) Future~String~
    }
    NotificationEngagementReporter <|.. RecordingEngagementReporter
    NotificationEngagementReporter <|.. VendureEngagementReporter
    NotificationEngagementReporter <|.. FaultTolerantEngagementReporter
    FaultTolerantEngagementReporter o-- NotificationEngagementReporter : inner
    NotificationInboxService o-- FaultTolerantEngagementReporter : wraps caller reporter
```

The wrapping is performed in the inbox constructor, not by the caller: whatever reporter is injected is immediately decorated, so fault tolerance is unconditional rather than opt-in. When no reporter is supplied the field stays `null` and reporting is silently skipped, which keeps the inbox usable in pure-Dart tests with no HTTP dependency at all.

Sources: [notification_engagement_reporter.dart](lib/src/data/engagement/notification_engagement_reporter.dart#L60-L65), [notification_engagement_reporter.dart](lib/src/data/engagement/notification_engagement_reporter.dart#L129-L174), [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L40-L49)

## The Event Model and Its Wire Contract

A `NotificationEngagementEvent` is an immutable value object carrying four required-or-optional facts: the `notificationId`, the preserved `deeplink` (nullable), the `action`, an epoch-millisecond `timestamp`, and an app-defined `payload` map echoed back verbatim. The single serialization method `toInput()` produces the GraphQL input map, **omitting** `deeplink` when null and `payload` when empty rather than sending nulls — a shape that keeps the mutation document tolerant of sparse events.

| Field | Type | Emitted when | Meaning |
| --- | --- | --- | --- |
| `notificationId` | `String` | always | The inbox entry the user engaged with |
| `deeplink` | `String?` | non-null | The route the notification carried |
| `action` | `String` | always | Wire value of the engagement action |
| `timestamp` | `int` | always | Epoch-ms of the interaction, taken from the OS |
| `payload` | `Map` | non-empty | App-defined data echoed from the delivery |

Sources: [notification_engagement_reporter.dart](lib/src/data/engagement/notification_engagement_reporter.dart#L25-L58)

The action enumeration is the semantic vocabulary of the seam, and its `wire` getter is the only place the Dart name is translated to the transport string.

| Dart value | Wire value | Intended meaning |
| --- | --- | --- |
| `opened` | `opened` | The user tapped the notification body and the app navigated |
| `read` | `read` | The entry was read from the profile tab without a tap |
| `readAll` | `read_all` | Every unread entry was cleared at once |

A precision note verified against the current implementation: only `opened` is actually emitted today, from `handleTap` when the tapped action is the default body action. The `read` and `readAll` values exist in the vocabulary and serialize correctly, but no call site reports them yet — `markRead`, `markAllRead`, and the reconcile path update local read state and the badge without firing an engagement event.

Sources: [notification_engagement_reporter.dart](lib/src/data/engagement/notification_engagement_reporter.dart#L5-L23), [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L88-L114), [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L281-L286)

## Vendure Delivery: Mutation Shape and Acceptance Rules

`VendureEngagementReporter` posts a standard GraphQL-over-HTTP JSON body — `query` plus `variables` — to a configurable endpoint such as `https://shop.example.com/shop-api`, merging caller headers over a `content-type: application/json` default. Because Vendure schemas are project-specific, the mutation document is a constructor parameter; the default targets a custom `trackNotificationEngagement` mutation returning an `id`, and `inputVariable` names the variable the input map binds to (default `input`).

```mermaid
sequenceDiagram
    participant App
    participant Inbox as NotificationInboxService
    participant FT as FaultTolerantEngagementReporter
    participant V as VendureEngagementReporter
    participant API as Vendure shop-api
    App->>Inbox: handleTap(interaction)
    Inbox->>Inbox: mark read + syncBadge
    Inbox->>FT: report(opened event)
    FT->>V: report(event)
    V->>API: POST GraphQL mutation
    API-->>V: 2xx status + body
    V-->>FT: accepted?
    FT-->>Inbox: bool (failures counted)
    Inbox-->>App: deeplink
```

Acceptance is judged by three ordered rules, and the ordering matters: the status code is checked first, then the empty-body case, then the GraphQL `errors` key. This is what makes the reporter correct against real infrastructure rather than only against a textbook server.

| Response shape | Verdict | Rationale |
| --- | --- | --- |
| Status outside `200..299` | `false` | Transport or gateway rejection |
| Any 2xx with an empty body | `true` | A 204-class acceptance carries no payload |
| 2xx body without an `errors` key | `true` | Normal GraphQL `data` envelope |
| 2xx body containing `errors` | `false` | Partial or full mutation failure |
| Any thrown exception | `false` | Socket errors, DNS, malformed JSON |

The 2xx family is accepted deliberately rather than pinning `200`, since gateways legitimately rewrite statuses to 201/202/204. All exceptions are swallowed into `false` by a bare `catch`, so the transport layer never leaks an error to the caller.

Sources: [notification_engagement_reporter.dart](lib/src/data/engagement/notification_engagement_reporter.dart#L67-L126)

## Fault Tolerance and Failure Observability

`FaultTolerantEngagementReporter` converts every failure mode into a counted, reported, non-throwing result. It increments `failures` and invokes the optional `onError(event, error)` hook for **both** failure shapes — a `false` return (the common Vendure path: HTTP 500 or a GraphQL `errors` payload) and a thrown exception — synthesizing a `StateError('report rejected by backend')` for the former so the hook signature stays uniform. The report method itself never propagates.

Sources: [notification_engagement_reporter.dart](lib/src/data/engagement/notification_engagement_reporter.dart#L141-L174)

The inbox exposes the running total as `engagementFailures`, refreshed after each report by copying `failures` off the wrapper. That counter is the observability surface: the tap still navigates, the entry still lands in read state, and the badge still resyncs, while the failure is visible to whoever owns the metrics.

```mermaid
flowchart TD
    A[handleTap] --> B{entry exists?}
    B -- no --> Z[return null, report nothing]
    B -- yes --> C{readAt null?}
    C -- yes --> D[stamp readAt + syncBadge]
    C -- no --> E{actionId == default?}
    D --> E
    E -- no --> Y[return deeplink, no event]
    E -- yes --> F[report opened event]
    F --> G[engagementFailures = tolerant.failures]
    G --> Y
```

Two gates govern whether an event fires at all. An unknown `notificationId` returns `null` and reports nothing. A non-`default` `actionId` — a custom action button such as `snooze` — still navigates and still marks the entry read, but is not an `opened` engagement; a swipe-dismiss never reaches Dart because the native layer filters it.

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L135-L162), [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L274-L286)

## Wiring the Reporter

The reporter is an optional constructor argument on `NotificationInboxService` and an optional named argument on `registerNotificationDependencies`, threaded through to the inbox the service locator builds. The `vendureEngagementReporter` factory is a thin convenience over the class, and it **requires** a caller-owned `http.Client` by design: a helper minting a fresh client per call would leak one socket per engagement event, so the client's lifetime is bound to the app's.

| Parameter | Required | Default | Purpose |
| --- | --- | --- | --- |
| `client` | yes | — | Shared `http.Client`, closed with the app |
| `endpoint` | yes | — | Vendure GraphQL URL |
| `headers` | no | `{}` | Auth, tenant, or tracking headers |
| `document` | no | `defaultDocument` | Project-specific mutation |
| `inputVariable` | no | `input` | Variable name bound to the input map |

Sources: [notification_engagement_reporter.dart](lib/src/data/engagement/notification_engagement_reporter.dart#L176-L193), [notification_service.dart](lib/src/notification_service.dart#L171-L200), [pubspec.yaml](pubspec.yaml#L11-L16)

## Verification Surface

The behaviour above is pinned by three test groups that use `package:http/testing.dart`'s `MockClient` to capture the outbound request, plus two tiny reporters for the failure shapes.

| Guarantee | How it is proven |
| --- | --- |
| Mutation is GraphQL with the right variables | Captured body contains `trackNotificationEngagement`; `variables.input` carries id, deeplink, `opened`, timestamp |
| `errors` payload and HTTP 500 report `false` | Two `MockClient` reporters, both asserted `isFalse` |
| Whole 2xx family accepted | 201 with data and 204 with empty body both `isTrue` |
| `onError` fires for `false` and for throws | `_FailingReporter` and `_ThrowingReporter` both reach the hook |
| Tap navigates, reads, badges, and reports | `handleTap` returns the deeplink, unread count drops to 0, one `opened` event |
| Non-default action navigates but stays silent | `actionId: 'snooze'` yields the deeplink and zero events |
| Reporter failure never breaks navigation | `_FailingReporter` still returns `app://x` with `engagementFailures == 1` |

Sources: [notification_inbox_test.dart](test/notification_inbox_test.dart#L470-L559), [notification_inbox_test.dart](test/notification_inbox_test.dart#L561-L587), [notification_inbox_test.dart](test/notification_inbox_test.dart#L222-L356), [notification_inbox_test.dart](test/notification_inbox_test.dart#L916-L938)

## Where to Go Next

Engagement reporting sits downstream of the inbox engine, so the natural reading order continues outward from here. Read [Inbox Accumulation, Monotonic Read-State Reconciliation, and Badge Synchronization](14-inbox-accumulation-monotonic-read-state-reconciliation-and-badge-synchronization) for the state machine that produces the entries being reported on, then [Notification V2 Port: Channels, Importance, and Interaction Streams](13-notification-v2-port-channels-importance-and-interaction-streams) for the `NotificationInteraction` shape whose `actionId` and `timestamp` feed the event. For the transport that carries the tap into Dart in the first place, see [Native-to-Dart Tap Forwarding and Cold-Start Buffering](19-native-to-dart-tap-forwarding-and-cold-start-buffering), and for registration mechanics consult [Dependency Injection and Service Registration](10-dependency-injection-and-service-registration).