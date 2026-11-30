Every package in the Zuraffa notifications fleet ships under **one shared version number**, and no version-bump may merge until that exact version is verifiably resolvable on pub.dev. This page explains the two coupled mechanisms that enforce that contract: the **mono-versioning policy** that keeps the app package and its four federated sub-packages moving in lockstep, and the **registry resolvability gate** — a CI workflow plus a pre-publish compile gate — that turns "the registry cannot resolve this version" from a silent consumer breakage into a hard, visible CI failure. The motivating failure is concrete: release 7.4.0 carried `version: 7.4.0` in every pubspec while pub.dev stayed at 7.3.8, so every downstream consumer pinning `^7.4.0` went unresolvable and nothing in CI caught it.

Sources: [publish-gate.yml](.github/workflows/publish-gate.yml#L1-L18), [PUBLISH.md](PUBLISH.md#L1-L7)

## The Mono-Versioning Contract

The fleet is not five independently versioned packages — it is one logical release wearing five pubspec files. The **app package** `zuraffa_notifications` sits at the root, and four federated sub-packages (`zuraffa_notifications_platform_interface`, `zuraffa_notifications_android`, `zuraffa_notifications_ios`, `zuraffa_notifications_macos`) implement the platform ports beneath it. The policy is stated plainly: *every package in the zuraffa fleet shares one version number*, bumped together via a single fleet script, and any version change must update the README install guide to that release in the same commit.

The following diagram shows the version topology the gate reasons about. The root package and its sub-packages are all publishable and all checked; the `example/` app is deliberately excluded because it is `publish_to: none`.

```mermaid
graph TD
    subgraph Fleet["Publishable fleet — one shared version"]
        ROOT["zuraffa_notifications<br/>version: 7.6.2"]
        PI["zuraffa_notifications_platform_interface<br/>version: 7.6.1"]
        AND["zuraffa_notifications_android<br/>version: 7.6.1"]
        IOS["zuraffa_notifications_ios<br/>version: 7.6.1"]
        MAC["zuraffa_notifications_macos<br/>version: 7.6.1"]
    end
    EX["zuraffa_notifications_example<br/>publish_to: none — SKIPPED"]
    ROOT --> PI
    ROOT --> AND
    ROOT --> IOS
    ROOT --> MAC
    PI --> AND
    PI --> IOS
    PI --> MAC
    EX -.depends on.-> ROOT
    GATE{"publish-gate<br/>exact version on pub.dev?"}
    Fleet --> GATE
```

A snapshot of the current tree makes the "one version, mid-bump" state visible: the root has already advanced to `7.6.2` while the sub-packages and example still read `7.6.1`. That transient skew is exactly the state the gate exists to police — the bump is not "done" until every publishable pubspec's version is live on the registry.

| Package | Role | Current `version:` | Publishable | Gate behavior |
| --- | --- | --- | --- | --- |
| `zuraffa_notifications` | App / facade | 7.6.2 | Yes | Checked against pub.dev |
| `zuraffa_notifications_platform_interface` | Platform port + codec | 7.6.1 | Yes | Checked against pub.dev |
| `zuraffa_notifications_android` | Android native impl | 7.6.1 | Yes | Checked against pub.dev |
| `zuraffa_notifications_ios` | iOS native impl | 7.6.1 | Yes | Checked against pub.dev |
| `zuraffa_notifications_macos` | macOS native impl | 7.6.1 | Yes | Checked against pub.dev |
| `zuraffa_notifications_example` | Example app | 7.6.1 | No (`publish_to: none`) | Skipped |

Sources: [pubspec.yaml](pubspec.yaml#L1-L3), [platform_interface pubspec](zuraffa_notifications_platform_interface/pubspec.yaml#L1-L3), [example pubspec](example/pubspec.yaml#L1-L4), [PUBLISH.md](PUBLISH.md#L6-L7)

## What "Resolvable" Actually Means

The gate's definition of resolvable is deliberately **stricter than what `pub get` enforces for a dependency**. When you declare `zuraffa_notifications: ^7.6.1`, `pub get` will accept *any* registry version inside that caret range. The gate does not care about ranges — it requires the pubspec's **exact `version:` string** to appear in the registry's published version list for that package. A package that is entirely absent from the registry is the same hole in its first-publish form, and it fails too.

This distinction is the entire point. A version-bump PR must stay red until the matching `dart pub publish` has actually landed, because a caret constraint in the wild is only satisfiable if the concrete version it was cut against exists on the other side.

```mermaid
flowchart TD
    A["Read each publishable pubspec.yaml"] --> B{"publish_to: none?"}
    B -- yes --> S["skip (example app)"]
    B -- no --> C["Extract name + exact version"]
    C --> D["GET pub.dev/api/packages/&lt;name&gt;"]
    D --> E{"HTTP 404?"}
    E -- yes --> F["FAIL: never published — first-publish hole"]
    E -- no --> G{"exact version in versions list?"}
    G -- yes --> OK["ok: resolvable"]
    G -- no --> H["FAIL: not resolvable — publish per PUBLISH.md"]
    F --> X["exit 1 — gate red"]
    H --> X
```

The workflow scans the whole tree with `rglob("pubspec.yaml")` but refuses to widen into `.dart_tool`, `build`, or `.git`, and short-circuits any pubspec carrying `publish_to: none`. For each remaining package it extracts `name` and `version`, queries the registry, and compares the exact version against the returned list — printing the registry's current `latest` in the failure message so the operator sees precisely how far behind the bump is.

Sources: [publish-gate.yml](.github/workflows/publish-gate.yml#L13-L18), [publish-gate.yml](.github/workflows/publish-gate.yml#L181-L199), [publish-gate.yml](.github/workflows/publish-gate.yml#L242-L251)

## Trigger Topology and the Master-Branch Fix

The gate runs on two triggers, and both were shaped by real misses. On `push` it targets `master` — the repository's actual default branch — because the trigger once named `main`, a branch this repo does not have, so the entire post-merge half of the gate silently never ran. On `pull_request` it is path-filtered to `**/pubspec.yaml` and the workflow file itself, so ordinary source PRs do not pay the registry-check cost while any version change always does.

| Trigger | Scope | Rationale |
| --- | --- | --- |
| `push` | `branches: [master]` | Post-merge verification on the real default branch (was wrongly `main`) |
| `pull_request` | `paths: **/pubspec.yaml`, the workflow | Pre-merge gate on any version change; cheap for source-only PRs |

The job runs on `ubuntu-latest` with a 10-minute timeout, `contents: read` permissions, and a per-ref concurrency group that cancels superseded runs — keeping the check fast and preventing stacked red runs from a rapid series of pushes.

Sources: [publish-gate.yml](.github/workflows/publish-gate.yml#L30-L54)

## Host-Fact Hardening: TLS Bundles and Transient Retries

A resolvability gate that goes red for reasons unrelated to the repository is noise, and two host facts threatened exactly that. First, the check is a bare `python3` making HTTPS calls; a Python build with no usable CA bundle (the python.org framework build, missing `certifi`) makes every `urlopen` die with `SSL: CERTIFICATE_VERIFY_FAILED`. Before the loop, the script resolves a usable bundle itself, most-specific first: the ambient default context (honoring an operator's `SSL_CERT_FILE`/`SSL_CERT_DIR`, but only after a real probe to the registry proves it verifies), then the `certifi` wheel, then well-known system bundles across macOS, Debian/Ubuntu, RHEL/Fedora, and Homebrew. Only when none load does it fail — and then with the `SSL_CERT_FILE=…` remedy in the message rather than a raw TLS stacktrace.

Second, the retry loop distinguishes transient blips from permanent host facts. A certificate-verification failure is **not** retried (it reaches the loop as a `URLError` wrapping an `ssl.SSLCertVerificationError`), because three attempts only burn 5s + 10s per package before reporting the same answer. Genuine transients — truncated handshakes (`SSLEOFError`/`SSLSyscallError`), connect blips, DNS hiccups, timeouts, and 429/5xx — keep their bounded retry. A 404 is never retried: it is the signal, not noise.

| Failure class | Retry? | Reported as |
| --- | --- | --- |
| Cert verification (`SSLCertVerificationError`) | No | Not transient, not retried |
| Truncated handshake / connect / DNS / timeout | Yes (3 attempts) | Unreachable after retries |
| HTTP 429 / 500 / 502 / 503 / 504 | Yes (3 attempts) | Lookup failed (HTTP n) |
| HTTP 404 | No | Not published at all — first-publish hole |
| Exact version absent from list | N/A | Not resolvable (latest is X) |

Sources: [publish-gate.yml](.github/workflows/publish-gate.yml#L20-L29), [publish-gate.yml](.github/workflows/publish-gate.yml#L109-L158), [publish-gate.yml](.github/workflows/publish-gate.yml#L160-L179), [publish-gate.yml](.github/workflows/publish-gate.yml#L205-L241)

## The Compile Gate: Resolvability Cannot Catch Non-Compiling Swift

Registry resolvability proves a version *exists*; it says nothing about whether the native code compiles. The 7.3.x line shipped non-compiling macOS Swift, and 7.4.0 repeated it — nothing built the plugin before `dart pub publish`. The **pre-publish compile gate** closes that adjacent hole by building the example app (which compiles the plugin's Swift through the real Xcode toolchain) once, before the repo's first package publishes.

The subtlety is dependency resolution timing: the example resolves its fleet deps at `^<version>`, which pub.dev cannot satisfy *before this very publish*. The gate therefore injects **transient `dependency_overrides` path entries** pointing at sibling checkouts, builds, and then restores `example/pubspec.yaml` via a `trap` on `EXIT` — so the working tree stays publish-clean on both the success and failure paths. A missing sibling checkout is a hard error; the gate never compiles against a resolution it cannot verify.

```mermaid
sequenceDiagram
    participant Op as publish_fleet.sh
    participant Gate as prepublish_compile_gate.sh
    participant Ex as example/pubspec.yaml
    participant XC as Xcode toolchain
    Op->>Gate: run once before first publish
    Gate->>Gate: verify sibling checkouts exist
    Gate->>Ex: inject transient path overrides (skip existing keys)
    Gate->>XC: flutter build macos --release
    XC-->>Gate: compile macOS plugin Swift
    Gate->>Ex: trap restore (checkout pubspec + lock)
    Note over Gate,Ex: working tree clean on success AND failure
```

The injector is careful to **not re-append keys the section already overrides** — the committed example already carries the `zuraffa_permissions` sibling overrides and the fleet-wide `xml` pin, and blindly re-appending them emitted a duplicate mapping key that crashed the pub tooling before any Swift compiled. That regression is pinned by a dedicated unit harness which extracts the gate's own injection python from its heredoc (never a substitute copy) and runs it against a fixture laid out exactly as the fleet run laid it out.

Sources: [prepublish_compile_gate.sh](scripts/prepublish_compile_gate.sh#L1-L16), [prepublish_compile_gate.sh](scripts/prepublish_compile_gate.sh#L37-L74), [prepublish_compile_gate_test.dart](test/unit/prepublish_compile_gate_test.dart#L1-L15)

## Localizing the Gate Without a Second Copy

Because the private repos have no GitHub Actions budget, a remote `ci` run ends in ~3s with no steps executed — the red check is noise, not signal. `scripts/local_ci.sh` restores a real answer by **parsing `.github/workflows/*` at run time**, selecting the workflow that fires for the simulated event (default `pull_request`), and executing its jobs and steps in order. There is no duplicated workflow to drift: edit the workflow and the local run changes with it. The publish registry check is therefore runnable locally with the exact same step set CI uses, differing only in host platform (Linux vs. local), which the script announces rather than silently guessing.

| Concern | CI (GitHub Actions) | Local (`local_ci.sh`) |
| --- | --- | --- |
| Workflow source | `.github/workflows/publish-gate.yml` | Same file, parsed at runtime |
| Registry check | `python3` heredoc on ubuntu | Same step, local host |
| Secrets / context | Real GitHub context | Skipped with reason, or `LOCAL_CI_SECRET_*` |
| Network dependence | Yes (pub.dev) | Yes — same bounded retries |

Sources: [local_ci.sh](scripts/local_ci.sh#L1-L12), [assessment.md](.specify/chores/commit-local-ci-gate/assessment.md#L63-L69), [test_local_ci_script_test.dart](test/unit/test_local_ci_script_test.dart#L1-L11)

## Operator Checklist: Cutting a Fleet Release Cleanly

A green gate is the *output* of a correct release sequence, not a substitute for one. The dependency-bump rule adds the final obligation: before any release, resolve the lockfile and align declared caret constraints to what actually resolved, then file a chore issue for anything `pub outdated` reports as held back — the publish continues, but the staleness must be recorded.

1. Bump the **whole fleet** to one version with the fleet script, and update the README install guide in the same change.
2. Run the **pre-publish compile gate** so the macOS Swift is proven to compile before anything publishes.
3. `dart pub publish` each package so the exact version lands on pub.dev.
4. Push/merge to `master` — the **resolvability gate** now passes because every exact version exists on the registry.
5. Resolve the lockfile, align constraints, and file the upgrade chore for held-back packages.

Sources: [PUBLISH.md](PUBLISH.md#L6-L7), [AGENTS.md](AGENTS.md#L240-L265), [publish-gate.yml](.github/workflows/publish-gate.yml#L4-L11)

## Where to Go Next

The resolvability gate is one of two quality gates in this repo. For the concurrency-capped test harness that keeps these scripts honest, continue to [Test Suite Architecture and Concurrency Controls](23-test-suite-architecture-and-concurrency-controls). For the local execution mechanics that mirror this gate on your machine, see [Local CI Execution and Pre-Publish Compile Verification](7-local-ci-execution-and-pre-publish-compile-verification). To understand *why* the fleet is split into five packages whose versions must move together, read [Federated Package Topology and Hexagonal Port Architecture](9-federated-package-topology-and-hexagonal-port-architecture).