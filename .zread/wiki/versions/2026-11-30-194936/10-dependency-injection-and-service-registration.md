This page dissects how `zuraffa_notifications` wires its object graph: a **generated GetIt service-locator tree** for the Clean-Architecture `NotificationRequest` stack, and a **hand-written registration function** for the app-facing `NotificationService` facade. Understanding both surfaces — and the seam that connects the core package to its federated platform siblings — is the prerequisite for extending the package, writing deterministic tests, or debugging "why is my port the in-memory one?" surprises.

Sources: [service_locator.dart](lib/src/di/service_locator.dart#L1-L11), [notification_service.dart](lib/src/notification_service.dart#L171-L200)

## Two Parallel Registration Surfaces

The package deliberately maintains **two independent dependency-injection mechanisms** that never touch each other. The first is a fully generated `GetIt` tree under `lib/src/di/` that resolves the domain-driven `NotificationRequest` use cases. The second is a single hand-authored function, `registerNotificationDependencies`, that wires the runtime notification facade (`NotificationPort`, `NotificationInboxService`, `NotificationService`). The generated tree is scaffolding for the hexagonal data layer, while the hand-written function is the actual composition root that application code and tests call.

Sources: [index.dart](lib/src/di/index.dart#L1-L16), [notification_service.dart](lib/src/notification_service.dart#L171-L200)

```mermaid
classDiagram
    class GeneratedDITree {
        <<lib/src/di>>
        +setupDependencies(GetIt)
        +registerAllUseCases(GetIt)
        +registerAllDataSources(GetIt)
    }
    class HandWrittenRegistration {
        <<notification_service.dart>>
        +registerNotificationDependencies(GetIt, opts)
        +setPlatformNotificationPortFactory(factory)
        +_defaultNotificationPort() NotificationPort
    }
    class NotificationRequestUseCase {
        <<domain/usecases>>
        +execute(params, cancelToken)
    }
    class NotificationService {
        <<app facade>>
        +ensurePermission()
        +showNow()
        +handleTap()
    }
    GeneratedDITree ..> NotificationRequestUseCase : registers
    HandWrittenRegistration ..> NotificationService : registers
    HandWrittenRegistration ..> NotificationPort : resolves
```

The two surfaces are intentionally decoupled: the generated tree knows nothing about `NotificationService`, and the hand-written registration knows nothing about use cases. This separation lets the data-layer scaffold be regenerated wholesale by Zorphy without disturbing the runtime composition root.

Sources: [index.dart](lib/src/di/index.dart#L1-L16), [notification_service.dart](lib/src/notification_service.dart#L147-L200)

## The Generated Service Locator

Every file in the `lib/src/di/` tree carries a `// GENERATED - DO NOT EDIT` banner and is produced by the Zorphy builder. The entry point, `service_locator.dart`, exposes the process-wide locator as `final GetIt getIt = GetIt.instance;`, re-exports `GetIt` from the `zuraffa` package, and re-exports `setupDependencies` so callers have a single import surface. The orchestrator `setupDependencies(GetIt getIt)` invokes `registerAllUseCases(getIt)` **before** `registerAllDataSources(getIt)`, establishing a deterministic top-down registration order.

Sources: [service_locator.dart](lib/src/di/service_locator.dart#L1-L11), [index.dart](lib/src/di/index.dart#L1-L16)

| File | Responsibility | Registration order |
| --- | --- | --- |
| `service_locator.dart` | Owns `GetIt.instance`, re-exports `GetIt` + `setupDependencies` | — |
| `index.dart` | `setupDependencies` orchestrator | Use cases → Data sources |
| `datasources/index.dart` | `registerAllDataSources` aggregator | Datasource first |
| `usecases/index.dart` | `registerAllUseCases` aggregator | 4 use cases |
| `*_di.dart` (leaves) | Concrete `registerLazySingleton<T>` calls | Per-type |

Sources: [index.dart](lib/src/di/index.dart#L1-L16), [datasources/index.dart](lib/src/di/datasources/index.dart#L1-L11), [usecases/index.dart](lib/src/di/usecases/index.dart#L1-L17)

## Registration Lifecycle and the Lazy Singleton Pattern

Every leaf registration uses `getIt.registerLazySingleton<T>(...)`. This is the single most important lifecycle decision in the package: **no object is constructed at registration time**. The factory closure is stored and only invoked the first time `getIt<T>()` is called, after which the same instance is reused for the process lifetime. This keeps app startup cheap and defers any I/O or platform-channel setup until a notification flow actually needs the object.

Sources: [notification_request_remote_datasource_di.dart](lib/src/di/datasources/notification_request_remote_datasource_di.dart#L6-L10), [create_notification_request_usecase_di.dart](lib/src/di/usecases/create_notification_request_usecase_di.dart#L7-L13)

The datasource leaf registers the **concrete** `NotificationRequestRemoteDataSource`, whose factory takes no arguments. Each use-case leaf, by contrast, registers against its abstract base type and resolves its repository dependency inline via `getIt<NotificationRequestRepository>()` inside the factory closure — the classic "resolve-on-first-use" lazy wiring.

Sources: [notification_request_remote_datasource_di.dart](lib/src/di/datasources/notification_request_remote_datasource_di.dart#L7-L9), [get_notification_request_usecase_di.dart](lib/src/di/usecases/get_notification_request_usecase_di.dart#L7-L11)

```mermaid
flowchart TD
    A["setupDependencies(getIt)"] --> B["registerAllUseCases"]
    A --> C["registerAllDataSources"]
    B --> B1["CreateNotificationRequestUseCase"]
    B --> B2["DeleteNotificationRequestUseCase"]
    B --> B3["GetNotificationRequestListUseCase"]
    B --> B4["GetNotificationRequestUseCase"]
    C --> C1["NotificationRequestRemoteDataSource (concrete)"]
    B1 -. "getIt&lt;NotificationRequestRepository&gt;()" .-> R["NotificationRequestRepository (abstract)"]
    B2 -. "getIt&lt;NotificationRequestRepository&gt;()" .-> R
    B3 -. "getIt&lt;NotificationRequestRepository&gt;()" .-> R
    B4 -. "getIt&lt;NotificationRequestRepository&gt;()" .-> R
    C1 -. "implements" .-> D1["NotificationRequestDataSource (abstract)"]
```

Sources: [index.dart](lib/src/di/index.dart#L10-L13), [usecases/index.dart](lib/src/di/usecases/index.dart#L9-L14), [create_notification_request_usecase_di.dart](lib/src/di/usecases/create_notification_request_usecase_di.dart#L8-L12)

## The Dependency Resolution Graph and a Scaffold Gap

The intended hexagonal flow is `UseCase → NotificationRequestRepository (port) → NotificationRequestDataSource (port) → NotificationRequestRemoteDataSource (adapter)`. The use cases depend only on the abstract `NotificationRequestRepository`, and the concrete `DataNotificationRequestRepository` implements that port by delegating to a `NotificationRequestDataSource`. This is textbook dependency inversion: the domain layer owns the abstract repository, the data layer owns the concrete adapter.

Sources: [notification_request_repository.dart](lib/src/domain/repositories/notification_request_repository.dart#L8-L15), [data_notification_request_repository.dart](lib/src/data/repositories/data_notification_request_repository.dart#L10-L16), [notification_request_datasource.dart](lib/src/data/datasources/notification_request/notification_request_datasource.dart#L6-L13)

A precise reading of the generated tree reveals a **scaffold gap** worth internalizing: the use-case factories resolve `getIt<NotificationRequestRepository>()`, yet no file in `lib/src/di/` registers a binding for `NotificationRequestRepository`, nor does anything bind the abstract `NotificationRequestDataSource` to the registered concrete `NotificationRequestRemoteDataSource`. The generated DI is therefore an incomplete skeleton — the repository binding (and the datasource-to-adapter alias) must be supplied by the consumer or a subsequent generation step before the use cases can resolve. Document this as verifiable fact, not speculation: the registrations present are the concrete remote datasource plus the four use cases, and nothing else.

Sources: [usecases/index.dart](lib/src/di/usecases/index.dart#L9-L14), [datasources/index.dart](lib/src/di/datasources/index.dart#L6-L8), [data_notification_request_repository.dart](lib/src/data/repositories/data_notification_request_repository.dart#L13-L15)

| Layer | Type | Registered in `lib/src/di/`? | Bound to |
| --- | --- | --- | --- |
| Use case | `CreateNotificationRequestUseCase` | Yes (lazy) | `NotificationRequestRepository` |
| Use case | `Delete/Get/GetList…UseCase` | Yes (lazy) | `NotificationRequestRepository` |
| Repository port | `NotificationRequestRepository` | **No** | — (gap) |
| Datasource port | `NotificationRequestDataSource` | **No** | — (gap) |
| Datasource adapter | `NotificationRequestRemoteDataSource` | Yes (lazy, concrete) | — |

Sources: [create_notification_request_usecase_di.dart](lib/src/di/usecases/create_notification_request_usecase_di.dart#L7-L13), [notification_request_remote_datasource_di.dart](lib/src/di/datasources/notification_request_remote_datasource_di.dart#L6-L10)

## The App-Facing Composition Root

The runtime composition root is `registerNotificationDependencies(GetIt getIt, {...})`. It uses Dart's cascade operator (`..`) to register three lazy singletons in sequence: `NotificationPort`, then `NotificationInboxService` (which itself resolves `getIt<NotificationPort>()`), then `NotificationService` (which resolves both `getIt<NotificationPort>()` and `getIt<NotificationInboxService>()`). Every parameter is optional and acts as a **test/override seam**: pass a fake `port`, a custom `permissions`, a pre-built `inbox`, an `engagement` reporter, or an `inboxStore`, and the registration uses it instead of constructing a default.

Sources: [notification_service.dart](lib/src/notification_service.dart#L171-L200)

| Parameter | Type | Role when omitted |
| --- | --- | --- |
| `port` | `NotificationPort?` | Falls back to `_defaultNotificationPort()` |
| `permissions` | `PermissionService?` | `NotificationService` builds `PermissionService()` |
| `inbox` | `NotificationInboxService?` | Built from `store` + `port` + `engagement` |
| `engagement` | `NotificationEngagementReporter?` | Passed through to the inbox (nullable) |
| `inboxStore` | `NotificationInboxStore?` | Inbox uses its own default store |

Sources: [notification_service.dart](lib/src/notification_service.dart#L172-L199), [notification_service.dart](lib/src/notification_service.dart#L43-L49)

## The Platform Port Factory Seam

Bridging the pure-Dart core to native notifications is handled by a **global factory pointer**, not by the DI tree. `setPlatformNotificationPortFactory(factory)` stores a `NotificationPort Function()` in the module-level `_platformPortFactory` variable. `_defaultNotificationPort()` then resolves to `_platformPortFactory?.call() ?? InMemoryNotificationAdapter()` — meaning the core stays pure Dart and testable until a federated platform package calls the setter. This is a service-location seam layered *underneath* GetIt, and it is the mechanism that makes the default port swappable without any registration call.

Sources: [notification_service.dart](lib/src/notification_service.dart#L147-L169)

```mermaid
sequenceDiagram
    participant App
    participant PlatformPkg as "Platform package registerWith()"
    participant Core as "Core (notification_service.dart)"
    participant GetIt
    App->>PlatformPkg: registerWith()
    PlatformPkg->>Core: setPlatformNotificationPortFactory(MethodChannelAdapter)
    App->>GetIt: registerNotificationDependencies(getIt)
    GetIt->>Core: _defaultNotificationPort() on first resolve
    Core-->>GetIt: platform adapter (or InMemoryNotificationAdapter)
    GetIt-->>App: getIt&lt;NotificationService&gt;()
```

Sources: [zuraffa_notifications_macos.dart](zuraffa_notifications_macos/lib/zuraffa_notifications_macos.dart#L8-L15), [notification_service.dart](lib/src/notification_service.dart#L156-L169)

The federated siblings activate this seam from their `registerWith()`. The macOS entry point sets `ZuraffaNotificationsPlatform.instance` and calls `setPlatformNotificationPortFactory(() => MethodChannelNotificationAdapter())`; the iOS entry point wires the platform interface and starts tap listening. The example app invokes `ZuraffaNotificationsMacOS.registerWith()` explicitly because `dartPluginClass` auto-registration is unreliable for path-overridden plugins.

Sources: [zuraffa_notifications_macos.dart](zuraffa_notifications_macos/lib/zuraffa_notifications_macos.dart#L9-L15), [zuraffa_notifications_ios.dart](zuraffa_notifications_ios/lib/zuraffa_notifications_ios.dart#L4-L9), [main.dart](example/lib/main.dart#L10-L18)

## Consuming the Locator and Test Isolation

Application code can either construct `NotificationService()` directly (its constructor self-defaults `port` and `permissions`) or resolve it from GetIt after registration. Tests exploit `GetIt.asNewInstance()` to obtain an isolated locator, register with an injected `PermissionService`, and then resolve the service — verifying the full wire-up end to end without touching the global `GetIt.instance`. This is the canonical pattern for deterministic, side-effect-free DI testing.

Sources: [notification_service.dart](lib/src/notification_service.dart#L31-L49), [notification_test.dart](test/notification_test.dart#L206-L220)

```dart
// Test isolation: a fresh locator, an injected permission gate, then resolve.
final getIt = GetIt.asNewInstance();
final permissions = PermissionService(
  port: InMemoryPermissionAdapter()
    ..setPromptOutcome('notifications', PermissionStatus.granted),
);
registerNotificationDependencies(getIt, permissions: permissions);

final service = getIt<NotificationService>();
expect(await service.showNow(id: 'di', title: 't', body: 'b'), isTrue);
```

Sources: [notification_test.dart](test/notification_test.dart#L209-L218)

## Generated vs. Hand-Written: A Boundary Map

The final mental model is a clean split between what Zorphy owns and what a human owns. Everything under `lib/src/di/` is regenerated and must never be hand-edited; the composition root and the platform factory seam live in `notification_service.dart` and are hand-maintained. The `build.yaml` file wires the `zorphy:zorphy` builder over `lib/src/**`, which is why the DI tree and the domain/data scaffolds all share the `GENERATED` banner.

Sources: [build.yaml](build.yaml#L1-L20), [service_locator.dart](lib/src/di/service_locator.dart#L1-L10), [notification_service.dart](lib/src/notification_service.dart#L147-L200)

| Concern | Location | Ownership | Editable |
| --- | --- | --- | --- |
| Use-case / datasource registration | `lib/src/di/**` | Zorphy generator | No (`GENERATED`) |
| App facade registration | `notification_service.dart` | Hand-written | Yes |
| Platform port factory | `notification_service.dart` | Hand-written | Yes |
| Codegen wiring | `build.yaml` | Hand-written | Yes |

Sources: [index.dart](lib/src/di/index.dart#L1-L15), [build.yaml](build.yaml#L1-L20), [notification_service.dart](lib/src/notification_service.dart#L171-L200)

## Where to Go Next

To understand *why* the `lib/src/di/` tree and the domain/data scaffolds carry the `GENERATED` banner and how the `zfa make … --repository` command produces them, continue to [Zorphy Code Generation and Clean Architecture Scaffolding](11-zorphy-code-generation-and-clean-architecture-scaffolding). For the broader hexagonal port topology that the DI graph instantiates, read [Federated Package Topology and Hexagonal Port Architecture](9-federated-package-topology-and-hexagonal-port-architecture). To see the resolved `NotificationService` in action — permission gating and delivery — proceed to [Notification Service Facade and Permission Gating](12-notification-service-facade-and-permission-gating). The in-memory defaults that make this wiring testable are covered in [In-Memory Adapters and Deterministic Scheduler Testing](17-in-memory-adapters-and-deterministic-scheduler-testing), and the isolation patterns shown here are part of the wider strategy in [Test Suite Architecture and Concurrency Controls](23-test-suite-architecture-and-concurrency-controls).