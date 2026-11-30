This page explains the two code-generation engines that keep `zuraffa_notifications` internally consistent: **Zorphy**, the annotation-driven Dart builder that turns terse abstract entity declarations into full immutable value types, and the **zfa CLI**, the scaffolding tool that stamps out the surrounding clean-architecture layers — repositories, use cases, datasources, and their GetIt registrations. Understanding both matters because the majority of the `lib/src` tree is generated, and the discipline of the codebase rests on knowing which files are machine-owned (never hand-edited) and which are deliberately hand-written to survive regeneration.

Sources: [README.md](README.md#L69), [pubspec.yaml](pubspec.yaml#L11-L20)

## The Two Generators and Their Division of Labor

The repository runs two distinct generators with different responsibilities and different override rules. Zorphy operates at build time through `build_runner`, consuming `@Zorphy`-annotated abstract classes and emitting the concrete value-type body. The `zfa` CLI operates ahead of time, stamping out whole files — the repository contract, its data-layer implementation, four use cases, the datasource pair, and every DI registration — each carrying a `// GENERATED - DO NOT EDIT` banner. The build configuration wires Zorphy alongside `json_serializable` and `source_gen`'s combining builder, all scoped to `lib/src/**` and `test/**`.

| Generator | Trigger | Scope | Banner | Override rule |
|-----------|---------|-------|--------|---------------|
| **Zorphy** | `build_runner` on `@Zorphy` annotation | Entity value-type bodies (`.zorphy.dart`) + JSON (`.g.dart`) | `// ZorphyGenerator` | Edit the abstract `$Entity` declaration, regenerate |
| **zfa CLI** | `zfa make <Entity> --methods=…` | Repos, usecases, datasources, DI | `// GENERATED - DO NOT EDIT` | Re-run the CLI; never hand-edit |
| **json_serializable** | `build_runner` | `fromJson`/`toJson` + enum maps | `// JsonSerializableGenerator` | Driven by Zorphy's `@JsonSerializable` |

Sources: [build.yaml](build.yaml#L1-L20), [notification_request.zorphy.dart](lib/src/domain/entities/notification_request/notification_request.zorphy.dart#L7-L11), [create_notification_request_usecase.dart](lib/src/domain/usecases/notification_request/create_notification_request_usecase.dart#L1-L2)

## The Zorphy Entity Pattern: Three Files, One Type

Every Zorphy entity is a **three-file bundle** orbiting a single logical type. The author writes only the abstract declaration file, defining a `$`-prefixed abstract class whose getters describe the shape. Zorphy then emits a `.zorphy.dart` part with the concrete immutable class, and `json_serializable` emits a `.g.dart` part for serialization. The abstract file declares both `part` directives and the `@Zorphy` annotation with two flags: `generateJson` and `generateCompareTo`.

```mermaid
flowchart TD
    A["Author writes<br/>notification_request.dart<br/>abstract class $NotificationRequest"] -->|"build_runner"| B["ZorphyGenerator<br/>notification_request.zorphy.dart"]
    A -->|"build_runner"| C["JsonSerializableGenerator<br/>notification_request.g.dart"]
    B -->|"@JsonSerializable"| C
    B -->|"emits"| D["Concrete NotificationRequest<br/>ctor + copyWith + == + hashCode"]
    B -->|"emits"| E["Extensions + Patch + Fields + CompareTo"]
    C -->|"emits"| F["fromJson / toJson + enum map"]
```

The abstract declaration is deliberately minimal — seven getters, no bodies — yet it fully determines the generated surface. This is the leverage point: the shape of the value type is declared once, and every derived artifact stays in lockstep.

Sources: [notification_request.dart](lib/src/domain/entities/notification_request/notification_request.dart#L1-L20), [scheduled_notification.dart](lib/src/domain/entities/scheduled_notification/scheduled_notification.dart#L10-L19), [notification_content.dart](lib/src/domain/entities/notification_content/notification_content.dart#L9-L16)

## What Zorphy Actually Emits

The generated `.zorphy.dart` body is far richer than the seven-line declaration implies. For `NotificationRequest` it produces a `final`-field constructor, a `fromJson` factory delegating to the `.g.dart` decoder, a null-skipping `copyWith`, a field-name dispatching `copyWithField<T>`, and a full `patchWith` / `Patch` mechanism for partial updates. It also emits `operator ==`, `hashCode`, `toString`, a `toJsonLean` that strips GraphQL `__typename` keys, a `NotificationRequest$` field enum, a `NotificationRequestFields` descriptor table for query construction, and a `compareToNotificationRequest` diff extension. The `@JsonSerializable(explicitToJson: true, checked: true)` annotation on the generated class is what routes the `.g.dart` companion.

| Generated member | Purpose |
|------------------|---------|
| Constructor + `final` fields | Immutable value type |
| `copyWith` | Null-skipping copy (cannot clear a nullable field) |
| `copyWithField<T>` / `patchWith` / `Patch` | Typed and partial mutation |
| `==` / `hashCode` / `toString` | Value semantics |
| `toJsonLean` | Serialization stripping `__typename` |
| `NotificationRequestFields` | Field descriptors for query building |
| `compareTo…` extension | Structural diff as thunks |

Sources: [notification_request.zorphy.dart](lib/src/domain/entities/notification_request/notification_request.zorphy.dart#L11-L58), [notification_request.zorphy.dart](lib/src/domain/entities/notification_request/notification_request.zorphy.dart#L233-L249), [notification_request.zorphy.dart](lib/src/domain/entities/notification_request/notification_request.zorphy.dart#L391-L481)

## Enums and the Barrel Convention

Zorphy also generates the enum layer and an `index.dart` barrel that re-exports every enum in the folder. The `NotificationImportance` enum shows the `@JsonValue` mechanism used to reconcile a Dart keyword-avoiding identifier (`default_`) with its wire value (`default`), and the `.g.dart` file emits the corresponding `_$NotificationImportanceEnumMap`. The barrel is stamped with an `// Auto-generated enum barrel file` header, and every entity imports through it (`import '../enums/index.dart'`) rather than reaching into individual enum files.

Sources: [notification_importance.dart](lib/src/domain/entities/enums/notification_importance.dart#L1-L12), [index.dart](lib/src/domain/entities/enums/index.dart#L1-L9), [notification_request.g.dart](lib/src/domain/entities/notification_request/notification_request.g.dart#L41-L46)

## The zfa-Scaffolded Clean Architecture Layers

The `zfa` CLI scaffolds a full vertical slice per entity. Its signature command is recorded verbatim in the generated headers — `zfa make NotificationRequest --methods=create,get,getList,delete --repository` — and it stamps out four layers. The **domain** layer holds the abstract `NotificationRequestRepository` contract; the **data** layer holds the `NotificationRequestDataSource` contract plus a `…RemoteDataSource` stub whose method bodies throw `UnimplementedError`; the data repository implements the domain contract by delegating to the datasource; and four **use cases** each extend zuraffa's `UseCase<Input, Output>` and call one repository method after a cancellation check.

```mermaid
flowchart TD
    subgraph Domain
        REPO["NotificationRequestRepository<br/>(abstract contract)"]
        UC["Create/Get/GetList/Delete<br/>UseCase extends UseCase"]
    end
    subgraph Data
        DS["NotificationRequestDataSource<br/>(abstract + Loggable, FailureHandler)"]
        RDS["RemoteDataSource<br/>(throws UnimplementedError)"]
        DREPO["DataNotificationRequestRepository<br/>implements domain contract"]
    end
    subgraph DI
        REG["registerAllUseCases / registerAllDataSources"]
    end
    UC -->|"calls"| REPO
    DREPO -->|"implements"| REPO
    DREPO -->|"delegates to"| DS
    RDS -->|"implements"| DS
    REG -->|"registerLazySingleton"| UC
    REG -->|"registerLazySingleton"| RDS
```

The layering is strictly one-directional: use cases depend on the domain repository abstraction, the data repository binds that abstraction to a datasource, and the datasource is the only layer that will eventually hold real I/O. Both the datasource and the data repository mix in `Loggable, FailureHandler` from zuraffa, giving the whole slice uniform logging and error handling without per-class boilerplate.

Sources: [notification_request_repository.dart](lib/src/domain/repositories/notification_request_repository.dart#L1-L17), [notification_request_datasource.dart](lib/src/data/datasources/notification_request/notification_request_datasource.dart#L1-L15), [notification_request_remote_datasource.dart](lib/src/data/datasources/notification_request/notification_request_remote_datasource.dart#L6-L35), [data_notification_request_repository.dart](lib/src/data/repositories/data_notification_request_repository.dart#L10-L38)

## Dependency Injection Scaffolding

The DI layer is entirely generated and follows a two-level tree. A top-level `setupDependencies(getIt)` calls `registerAllUseCases` and `registerAllDataSources`, each of which fans out to per-item registration functions. Every registration is a `registerLazySingleton` that resolves its constructor dependencies transitively through `getIt` — a use case registration pulls `getIt<NotificationRequestRepository>()`, so the container resolves the whole graph lazily on first access. The `service_locator.dart` file exposes the shared `GetIt.instance` and re-exports `setupDependencies`.

| File | Responsibility |
|------|----------------|
| `di/service_locator.dart` | Exposes `getIt` singleton |
| `di/index.dart` | `setupDependencies` → calls both `registerAll…` |
| `di/usecases/index.dart` | `registerAllUseCases` → 4 per-usecase registrations |
| `di/datasources/index.dart` | `registerAllDataSources` → datasource registration |
| `*_di.dart` | One `registerLazySingleton` per item |

Note that this generated `setupDependencies` is distinct from the hand-written `registerNotificationDependencies` in the service file, which wires the runtime notification stack (`NotificationPort`, `NotificationInboxService`, `NotificationService`) onto GetIt. The former is the zfa-scaffolded entity slice; the latter is the framework's public composition root.

Sources: [di/index.dart](lib/src/di/index.dart#L1-L15), [di/usecases/index.dart](lib/src/di/usecases/index.dart#L1-L16), [create_notification_request_usecase_di.dart](lib/src/di/usecases/create_notification_request_usecase_di.dart#L7-L13), [service_locator.dart](lib/src/di/service_locator.dart#L1-L11), [notification_service.dart](lib/src/notification_service.dart#L171-L200)

## Hand-Written Exceptions That Survive Regeneration

The generation discipline is not absolute — two categories of code are deliberately kept out of the generators, and recognizing them is essential to editing safely. The clearest case is `InboxNotificationReadState`, an extension kept hand-written precisely because Zorphy's null-skipping `copyWith` cannot clear a nullable field: `copyWith(readAt: null)` keeps the old value, so clearing a read stamp requires a field-by-field rebuild. Placing it on the entity as a hand-written extension means the inbox engine, its stores, and any consumer-supplied store all share one correct implementation that regeneration never overwrites. Likewise, `NotificationAction` is a fully hand-written value type (with its own `==`/`hashCode`) rather than a Zorphy entity, because it is a lightweight parameter object passed into the port, not a persisted entity.

| Code | Kind | Why hand-written |
|------|------|------------------|
| `InboxNotificationReadState` | Extension on generated entity | `copyWith` cannot clear nulls; must survive regen |
| `NotificationAction` | Plain value type | Parameter object, not a persisted entity |
| `registerNotificationDependencies` | Composition root | Framework public API, not per-entity scaffolding |

Sources: [inbox_notification_read_state.dart](lib/src/domain/entities/inbox_notification/inbox_notification_read_state.dart#L3-L36), [notification_action.dart](lib/src/domain/entities/notification_action/notification_action.dart#L1-L45), [CHANGELOG.md](CHANGELOG.md#L6)

## Regeneration Workflow and Guardrails

Regeneration is driven by `build_runner` (declared as a dev dependency) reading `build.yaml`, and the fleet rule is that entities are regenerated from scratch whenever the Zorphy toolchain is bumped — the 7.6.0 release raised `zorphy`/`zorphy_annotation` to `^2.5.1` and regenerated all entities. Because whole-tree generated files are machine-owned, the compile gate and local CI (which run `dart analyze` and the build) are what catch a stale or hand-corrupted generated file. The practical editing loop is: change the abstract `$Entity` declaration or re-run `zfa make`, then let `build_runner` reproduce the `.zorphy.dart` and `.g.dart` parts.

Sources: [pubspec.yaml](pubspec.yaml#L18-L23), [CHANGELOG.md](CHANGELOG.md#L14), [build.yaml](build.yaml#L1-L20)

## Where to Go Next

Having seen how the entity and layer scaffolding is produced, follow the reading path into the layers themselves: [Dependency Injection and Service Registration](10-dependency-injection-and-service-registration) covers the runtime composition root in depth; [Notification Service Facade and Permission Gating](12-notification-service-facade-and-permission-gating) and [Notification V2 Port: Channels, Importance, and Interaction Streams](13-notification-v2-port-channels-importance-and-interaction-streams) show how the generated `NotificationImportance` enum and entities are consumed; and [Inbox Accumulation, Monotonic Read-State Reconciliation, and Badge Synchronization](14-inbox-accumulation-monotonic-read-state-reconciliation-and-badge-synchronization) exercises the hand-written `InboxNotificationReadState` extension. For the surrounding topology that these slices plug into, see [Federated Package Topology and Hexagonal Port Architecture](9-federated-package-topology-and-hexagonal-port-architecture).