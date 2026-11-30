This page explains how the `zuraffa_notifications` test suite is organized, why it is split across three distinct layers with three different runners, and where the repository's **concurrency controls** actually live. The suite is not one `flutter test` invocation: it is a behavioral layer in pure Dart, a wire layer inside the platform-interface package, and a meta layer that reads the repository's own committed scripts, workflows and Swift source as text. Concurrency is controlled at three separate altitudes — a fleet-wide runner cap of **2**, strictly sequential gate execution locally, and a future-chain mutation serializer inside the file-backed inbox store that one dedicated test exists to prove. Understanding all three is what makes a red run interpretable rather than mysterious.

## The Suite at a Glance

Ninety-nine test declarations are spread over eleven files in three packages of the repository. The distribution follows the architecture rather than convenience: behavior that can be expressed against a port lives in the root package, anything that must cross a `MethodChannel` lives in the platform-interface package (the only other package here that declares a test dependency), and anything that guards a *committed artifact* — a shell script, a workflow heredoc, a Swift file, an Xcode project — lives under `test/unit/` and treats that artifact as its subject.

```mermaid
graph TD
    subgraph ROOT["root package — dart test"]
        A["notification_test.dart<br/>port + permission gate"]
        B["notification_v2_test.dart<br/>channels + interactions"]
        C["text_input_actions_test.dart<br/>quick-reply actions"]
        D["notification_inbox_test.dart<br/>inbox + file store + engagement"]
    end
    subgraph UNIT["test/unit — meta layer, dart test"]
        E["test_local_ci_script_test.dart"]
        F["prepublish_compile_gate_test.dart"]
        G["macos_identity_cast_test.dart"]
        H["example_macos_signing_test.dart"]
    end
    subgraph PI["platform interface — flutter test"]
        I["wire_codec_test.dart"]
        J["actions_wire_test.dart"]
    end
    subgraph EX["example app — flutter test"]
        K["widget_test.dart<br/>mocked method channels"]
    end
    A --> L["InMemoryNotificationAdapter<br/>+ InMemoryPermissionAdapter"]
    B --> L
    C --> L
    D --> M["InMemory / File inbox store<br/>+ MockClient http"]
    E --> N["scripts/local_ci.sh<br/>.github/workflows/publish-gate.yml<br/>AGENTS.md"]
    F --> O["scripts/prepublish_compile_gate.sh<br/>example/pubspec.yaml"]
    G --> P["SwiftZuraffaNotificationsPlugin.swift"]
    H --> Q["Runner.xcodeproj/project.pbxproj"]
    I --> R["NotificationWireCodec"]
    J --> R
```

| File | Cases | Runner | Subject under test |
| --- | --- | --- | --- |
| `test/notification_test.dart` | 11 | `dart test` | Port contract, in-memory scheduler, permission gating, DI registration |
| `test/notification_v2_test.dart` | 5 | `dart test` | Channels, interaction stream, v1 compatibility of the v2 adapter |
| `test/text_input_actions_test.dart` | 5 | `dart test` | Text-input action equality and typed reply transport |
| `test/notification_inbox_test.dart` | 38 | `dart test` | Accumulation, read state, badge sync, file store, engagement, reconcile |
| `test/unit/test_local_ci_script_test.dart` | 11 | `dart test` | The local CI gate and the publish-gate workflow, as committed |
| `test/unit/prepublish_compile_gate_test.dart` | 8 | `dart test` | The compile gate's pubspec injector, against a fleet-shaped fixture |
| `test/unit/macos_identity_cast_test.dart` | 8 | `dart test` | The committed macOS Swift source, as text |
| `test/example_macos_signing_test.dart` | 3 | `dart test` | The example Xcode project's re-sign phase |
| `zuraffa_notifications_platform_interface/test/wire_codec_test.dart` | 8 | `flutter test` | Wire map serialization |
| `zuraffa_notifications_platform_interface/test/actions_wire_test.dart` | 4 | `flutter test` | Method-channel show path with a mocked channel |
| `example/test/widget_test.dart` | 1 | `flutter test` | Example app smoke test over mocked channels |

The runner split is a dependency fact, not a style choice. The root package depends on `test` and `mocktail` only — no Flutter SDK dependency at all — so its tests execute in a bare Dart VM. The platform-interface package depends on `flutter_test` and therefore needs the Flutter tool. That is why the concurrency flag differs per layer, and why the fleet rule below names two commands rather than one.

Sources: [pubspec.yaml](pubspec.yaml#L18-L23), [zuraffa_notifications_platform_interface/pubspec.yaml](zuraffa_notifications_platform_interface/pubspec.yaml#L11-L23), [notification_test.dart](test/notification_test.dart#L1-L8)

## Layer One: Behavioral Tests Against Ports

The largest layer never touches a platform. Each test constructs a service with in-memory collaborators and asserts on observable state — a delivery log, a pending map, a badge integer, an inbox listing. `InMemoryNotificationAdapter` is the seam: it implements the port, records everything, and exposes `deliverDue(now)` as a manually driven scheduler tick, so a scheduled notification's deadline is a value the test chooses rather than a duration the test waits for. The canonical case reads as a specification of the boundary — nothing fires one millisecond early, it fires exactly once at the deadline, and it never fires twice.

Sources: [in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L1-L31), [in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L58-L71), [notification_test.dart](test/notification_test.dart#L26-L50)

The inbox tests extend the same discipline to persistence and to the network. The file-backed store is exercised against a real temporary directory, and the HTTP surface is replaced by `MockClient`, so the Vendure engagement reporter is verified by capturing the request it *would* have sent — URL, GraphQL query text, variables — without a socket. Fault tolerance is tested the same way: a reporter that throws and a reporter that answers with a GraphQL `errors` payload are both asserted to yield `false` rather than an exception.

Sources: [notification_inbox_test.dart](test/notification_inbox_test.dart#L470-L537), [notification_inbox_test.dart](test/notification_inbox_test.dart#L561-L589)

## Layer Two: Wire and Widget Tests Over Mocked Channels

Crossing the `MethodChannel` boundary requires the Flutter binding, which is why these tests live in the platform-interface package and the example app. Two details make them reliable. First, `TestWidgetsFlutterBinding.ensureInitialized()` plus `setMockMethodCallHandler` replaces the native side entirely. Second, and less obvious, `actions_wire_test.dart` explicitly assigns `ZuraffaNotificationsPlatform.instance = MethodChannelZuraffaNotifications()` in `setUp`, because in a bare test process no platform package runs `registerWith` — without that line the adapter would fall back to the no-op default platform and the show-path assertions would pass vacuously against nothing.

Sources: [actions_wire_test.dart](zuraffa_notifications_platform_interface/test/actions_wire_test.dart#L8-L25), [widget_test.dart](example/test/widget_test.dart#L1-L30)

## Layer Three: Meta Tests That Pin Committed Artifacts

The `test/unit/` layer inverts the usual relationship between test and subject. Its subjects are files in the repository, and its assertions are that those files still contain — or no longer contain — specific text. The stated rationale is that the real behavior is not unit-testable from Dart: Swift is not callable from a Dart test, and a `flutter build macos --release` is an operator gate rather than a unit test. So the tests pin the *fix* where it ships.

| Technique | Example | Why it is written this way |
| --- | --- | --- |
| Extract the committed script's own heredoc and run it | The compile gate's injection python, run against a fleet-shaped fixture tree | Never a substitute copy — the test exercises the code that actually ships |
| Black-box `--plan` / `--list` runs of the gate | `bash scripts/local_ci.sh --plan` | Parses and reports but executes nothing: fast, network-free, side-effect-free |
| Static pins on source text | `as? [String: Any]` present twice; `as? [String: Any?]` absent | The `Optional(<value>)` identity poison is invisible to a green build |
| Derive the expectation from the checkout | Default branch read from `origin/HEAD`, compared to the workflow's `push.branches` | A hardcoded `master` pin would be a tautology that survives a branch rename |

The extraction helpers are the load-bearing part of this pattern: a dedent for heredoc bodies that live indented under a `run: |` block scalar, a scanner that returns one top-level `def` by name, and a block scanner that walks a line plus its indented body. Each fails by returning empty, which the tests convert into a named failure such as `the registry check must be a python heredoc` rather than an obscure parse error.

Sources: [test_local_ci_script_test.dart](test/unit/test_local_ci_script_test.dart#L1-L92), [prepublish_compile_gate_test.dart](test/unit/prepublish_compile_gate_test.dart#L1-L52), [macos_identity_cast_test.dart](test/unit/macos_identity_cast_test.dart#L1-L40), [example_macos_signing_test.dart](test/example_macos_signing_test.dart#L1-L40)

## Determinism: Isolation by Temp Directory, Time by Argument

Every source of nondeterminism the suite could have is closed off deliberately. Tests that need a filesystem create their own directory with `Directory.systemTemp.createTemp(...)` and register `addTearDown(() => dir.delete(recursive: true))`, so no test can observe another's state and no artifact survives the run. Tests that need time pass it in: `deliverDue(4999)` versus `deliverDue(5000)`, and inbox entries are ingested with an explicit `receivedAt` rather than the service's `DateTime.now()` default, which is what makes newest-first ordering an assertion instead of a hope.

| Nondeterminism source | Control | Where |
| --- | --- | --- |
| Wall clock | `receivedAt` passed explicitly to `ingest` | Inbox accumulation and read-state tests |
| Scheduler timers | `deliverDue(now)` manual tick | Port and v2 adapter tests |
| Network | `MockClient` capturing the request | Engagement reporter tests |
| Shared filesystem | Per-test temp dir + `addTearDown` cleanup | File store and reconcile tests |
| Platform channels | `setMockMethodCallHandler` | Wire and widget tests |
| Missing host tooling | Visible `markTestSkipped` inside a test body | `python3`-dependent unit tests |

The skip discipline is explicit in the code and worth preserving when adding tests: a missing `python3` registers a *visible skipped test*, never a bare `return` from `main()`, because the latter registers zero tests and reads green. One residual clock read exists — a v2 test that stamps an interaction with `DateTime.now().millisecondsSinceEpoch` — and it is harmless only because that test asserts identity fields, not ordering.

Sources: [notification_inbox_test.dart](test/notification_inbox_test.dart#L358-L361), [notification_inbox_test.dart](test/notification_inbox_test.dart#L415-L444), [prepublish_compile_gate_test.dart](test/unit/prepublish_compile_gate_test.dart#L147-L173), [notification_v2_test.dart](test/notification_v2_test.dart#L124-L147)

## Concurrency Control at the Runner: The Fleet Cap of Two

The first and most consequential control is not in the test code at all — it is a fleet guard recorded in `AGENTS.md`. Test concurrency is capped at **2**, because a single un-capped `flutter test` fan once starved the shared host's services (load 260, tracked as `arrrrny/forklift#176`). The rule's second half explains why the cap cannot be expressed in a config file: `flutter test` ignores `dart_test.yaml` entirely — its only test-config file is `flutter_test_config.dart`, an execution hook — so the command-line flag is the sole lever, and it must be passed every time. This repository carries no `dart_test.yaml` and no `flutter_test_config.dart` at all, which means the flag is the *only* thing standing between a developer and an un-capped fan-out.

```sh
flutter test --concurrency=2
dart test -j 2
```

Two corollaries follow directly from the rule text. A repository whose `dart_test.yaml` does carry `concurrency: 2` already defaults to it for `dart test`, but the flag is still passed explicitly when overriding, and the number is **never raised** on a host that also runs the forklift pool. CI is expected to carry the same flags in `.github/workflows` — a statement that is currently vacuous here, because the only committed workflow is the publish gate, which runs no tests.

Sources: [AGENTS.md](AGENTS.md#L153-L173)

## Concurrency Control in the Code: The Test That Bites

The second control is inside the production code, and exactly one test exists to prove it. `FileNotificationInboxStore` serializes every mutation through `_serialized`, which chains each read-modify-write onto a persistent `Future<void>` tail so two overlapping operations cannot both read the same on-disk snapshot and then clobber each other. The tail is rebuilt with `onError: (_) {}` so a failed action does not poison every later mutation, while the caller still receives the original failure through the returned future.

```mermaid
sequenceDiagram
    participant T as "test (Future.wait)"
    participant S as "FileNotificationInboxStore"
    participant M as "_mutations tail"
    participant F as "inbox.json"
    T->>S: upsert(n0) … upsert(n19) x20
    S->>M: chain #1
    S->>M: chain #2 … chain #20
    M->>F: read → mutate → tmp write → rename (#1)
    M->>F: read → mutate → tmp write → rename (#2)
    Note over M,F: each read-modify-write starts only after the previous settled
    M-->>T: all 20 futures complete
    T->>S: list()
    S-->>T: 20 entries — none lost
```

The test itself is short and uncompromising: twenty `upsert` calls are launched through `Future.wait` against one store over one temp file, and the assertion is that `list()` returns twenty entries. Without serialization, the interleaving would let later writes overwrite earlier ones on a stale snapshot and the count would come back short — so this is a genuine concurrency test, not a smoke test that happens to use `async`.

Sources: [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L156-L178), [notification_inbox_test.dart](test/notification_inbox_test.dart#L446-L467)

The mechanism it guards is documented at the storage layer in [Inbox Persistence Stores: Atomic JSON Writes and Mutation Serialization](16-inbox-persistence-stores-atomic-json-writes-and-mutation-serialization), and the deterministic doubles the rest of the suite relies on in [In-Memory Adapters and Deterministic Scheduler Testing](17-in-memory-adapters-and-deterministic-scheduler-testing). This page covers only what the *suite* does with them.

## Concurrency Control at the Gate: Sequential Locally, Cancel-In-Progress in CI

The third control operates on the gates themselves, and the two environments differ in an instructive way. In GitHub Actions, the publish-gate job declares a concurrency group keyed on the ref with `cancel-in-progress: true`, so a superseded run for the same branch is cancelled rather than allowed to race the newer one. The local runner does not reproduce that: `scripts/local_ci.sh` never reads the `concurrency:` key at all. It selects the workflow for the simulated event, orders jobs topologically by `needs`, expands any matrix as a cross product, and executes every combination and every step **one at a time** in a single process.

| Aspect | GitHub Actions | `scripts/local_ci.sh` |
| --- | --- | --- |
| Job ordering | Parallel where `needs` allows | Topological `needs` order, strictly sequential |
| Matrix | One runner per combination | Combinations expanded and run one after another |
| `concurrency:` group | Honored; superseded runs cancelled | Not parsed — no effect locally |
| `timeout-minutes` | Enforced by the runner | Not enforced; a step runs to completion |
| Failed step | Later default steps skipped (`if: success()`) | Same: later steps without `if:` are skipped with that reason |
| `continue-on-error` | Advisory | Advisory, identically |

The practical consequence for a developer is that a local gate run is *more* serialized than CI, never less: if a suite passes locally under the cap of two with no step parallelism, it will not fail in CI for contention reasons. The gap runs the other way for timeouts — a step that hangs locally hangs indefinitely, so a wedged gate is killed by the operator rather than by the runner.

Sources: [publish-gate.yml](.github/workflows/publish-gate.yml#L46-L55), [local_ci.sh](scripts/local_ci.sh#L1029-L1046), [local_ci.sh](scripts/local_ci.sh#L1932-L1949), [local_ci.sh](scripts/local_ci.sh#L1180-L1210), [local_ci.sh](scripts/local_ci.sh#L1690-L1700)

## Failure Protocol: What Happens When a Test Goes Red

A red test in this repository is governed by a hard rule that sits at the top of `AGENTS.md` and takes precedence over every other rule. On any misfire — test failure, compilation error, runtime crash, unexpected output — the agent stops at the first occurrence, reports the failing command with expected versus actual output and a root cause to the owning repository, continues with a documented workaround so the task can proceed, and records that workaround in a code comment. The rule is stated twice, once for `zuraffa` itself and once for the repository, and it explicitly forbids skipping or rationalizing a failure away.

That protocol is why the suite's own conventions matter so much: a *visible* skip with a reason is a reportable host fact, whereas a silently empty test run is indistinguishable from success. When you add a test that depends on host tooling, follow the established shape — probe for the tool, and if it is absent register one skipped test that names it.

Sources: [AGENTS.md](AGENTS.md#L19-L37), [prepublish_compile_gate_test.dart](test/unit/prepublish_compile_gate_test.dart#L164-L173)

## Running the Suite

| Goal | Command | Notes |
| --- | --- | --- |
| Root package tests | `dart test -j 2` | Pure Dart VM; includes the `test/unit` meta layer |
| Platform-interface tests | `flutter test --concurrency=2` | Run inside `zuraffa_notifications_platform_interface/` |
| Example app smoke test | `flutter test --concurrency=2` | Run inside `example/`; channels are mocked |
| Static analysis | `dart analyze .` | Whole-tree; may surface local-only untracked paths |
| The real CI gate | `./scripts/local_ci.sh` | Parses and runs `.github/workflows/*`; currently the publish gate only |
| Plan without executing | `./scripts/local_ci.sh --plan` | What the meta tests use to stay fast and offline |

Never raise the concurrency number on a host that also runs the forklift pool, and pass the flag explicitly even where a config default exists. If a whole-tree analyzer step fails naming only gitignored or untracked paths, that is a local-only failure by the gate's own classification, not a repository regression.

Sources: [AGENTS.md](AGENTS.md#L153-L173), [AGENTS.md](AGENTS.md#L228-L233), [local_ci.sh](scripts/local_ci.sh#L1374-L1380)

## Where to Go Next

The gates this suite protects are documented in [Local CI Execution and Pre-Publish Compile Verification](7-local-ci-execution-and-pre-publish-compile-verification) and [Fleet Mono-Versioning and Pub Registry Resolvability Gate](22-fleet-mono-versioning-and-pub-registry-resolvability-gate). For the storage guarantees one test here defends, read [Inbox Persistence Stores: Atomic JSON Writes and Mutation Serialization](16-inbox-persistence-stores-atomic-json-writes-and-mutation-serialization); for the doubles that make the behavioral layer deterministic, read [In-Memory Adapters and Deterministic Scheduler Testing](17-in-memory-adapters-and-deterministic-scheduler-testing). The wire layer's serialization contract is in [Wire Protocol and Serialization Codec](18-wire-protocol-and-serialization-codec), and the native source that the Swift and Xcode meta tests pin is covered by [Apple Platforms (iOS and macOS): User Notification Center and Delegate Coexistence](20-apple-platforms-ios-and-macos-user-notification-center-and-delegate-coexistence) and [macOS Local Code Signing and Framework Team-ID Alignment](8-macos-local-code-signing-and-framework-team-id-alignment).