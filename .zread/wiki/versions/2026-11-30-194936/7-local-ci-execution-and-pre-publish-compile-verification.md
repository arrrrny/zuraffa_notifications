Private repositories in this fleet have **no GitHub Actions budget**, so a red CI check on a private repo is noise rather than signal — every run ends in ~3 seconds with zero steps executed. This page documents the two-pronged answer to that problem: a **local CI runner** that faithfully replays the committed workflow on your own machine, and a **pre-publish compile gate** that catches native code which never builds before it reaches the registry. Together with the committed unit harnesses that keep both gates honest, they turn "is this green?" into a question with a real, verifiable answer. The scope here is strictly the *local execution and compile verification* tooling — the registry mono-versioning policy and the broader test-suite architecture are covered on their own pages.

Sources: [local_ci.sh](scripts/local_ci.sh#L1-L12), [assessment.md](.specify/chores/commit-local-ci-gate/assessment.md#L9-L23)

## Why These Gates Exist

Two distinct failure modes motivated the tooling on this page, and each gate targets one of them. The **local CI gate** (`scripts/local_ci.sh`) exists because the private-repo merge check was unverifiable: the repository carries a real `pull_request` workflow (`publish-gate.yml`) but no committed local runner, so the merge gate could not be exercised before merging. The **pre-publish compile gate** (`scripts/prepublish_compile_gate.sh`) exists because a *resolvability* check cannot catch native Swift that never compiles — the 7.3.x line shipped non-compiling macOS Swift, and 7.4.0 repeated it, because nothing built the plugin before `dart pub publish`.

The design principle that ties them together is **single-source fidelity**: the local runner does not duplicate the workflow, it *parses* `.github/workflows/*` at run time and executes the matching jobs and steps in order, so editing the workflow changes the local run with no second copy to drift from. The compile gate similarly reuses the committed example app's own resolution rather than a hand-rolled lookalike.

Sources: [local_ci.sh](scripts/local_ci.sh#L8-L12), [prepublish_compile_gate.sh](scripts/prepublish_compile_gate.sh#L1-L16), [assessment.md](.specify/chores/commit-local-ci-gate/assessment.md#L11-L23)

## Architecture Overview

The diagram below shows how the three verification surfaces relate: the **committed workflow** is the source of truth, the **local runner** replays it, the **compile gate** builds the native plugin, and the **unit harnesses** pin all of it in place without ever duplicating the logic under test.

```mermaid
flowchart TD
    WF[".github/workflows/publish-gate.yml<br/>(registry-resolvable job)"]
    LCI["scripts/local_ci.sh<br/>(parses & replays workflows)"]
    PCG["scripts/prepublish_compile_gate.sh<br/>(flutter build macos --release)"]
    HARNESS["test/unit/*_test.dart<br/>(static pins + black-box runs)"]

    WF -->|"read at run time"| LCI
    LCI -->|"--plan / --list / --job / --event"| OP["Operator / merge task"]
    PCG -->|"builds example app"| XCODE["Real Xcode toolchain"]
    HARNESS -->|"extracts heredocs & PAIRS verbatim"| LCI
    HARNESS -->|"extracts injector python"| PCG
    HARNESS -->|"pins triggers & CA logic"| WF

    style WF fill:#e8f0fe
    style LCI fill:#e6f4ea
    style PCG fill:#fef7e0
    style HARNESS fill:#fce8e6
```

The critical property is the direction of the arrows from `HARNESS`: the tests never carry a *substitute copy* of the gate. They extract the runner's embedded Python, the compile gate's `PAIRS` array, and its injection heredoc **verbatim from the committed scripts**, then exercise those extracted fragments against fixtures. This is what lets a unit test prove a fix "where it ships" instead of testing a parallel reimplementation that could silently diverge.

Sources: [test_local_ci_script_test.dart](test/unit/test_local_ci_script_test.dart#L1-L11), [prepublish_compile_gate_test.dart](test/unit/prepublish_compile_gate_test.dart#L1-L15)

## Running the Local CI Gate

`scripts/local_ci.sh` is a Bash shim that locates the repository root and then `exec`s an embedded Python 3 program (delivered via a quoted heredoc, so the shell performs no expansion on the body). The Python program contains a small indentation-based YAML reader purpose-built for the shape GitHub Actions files use — it deliberately does not guess, raising `YamlError` with a line number on anything it cannot read. Invoked with no arguments it selects the workflow that runs for the simulated event (default `pull_request`) and executes every job and step in order.

Sources: [local_ci.sh](scripts/local_ci.sh#L58-L76), [local_ci.sh](scripts/local_ci.sh#L114-L121)

### Command-Line Surface

Every flag is parsed by a hand-rolled loop in `main(argv)`, which seeds defaults and then walks the argument list. The table below is the complete flag set with its default and effect.

| Flag | Default | Effect |
|------|---------|--------|
| *(none)* | — | Run every job of the selected workflow, in order |
| `--plan` / `--dry-run` | off | Print every step that *would* run; execute nothing |
| `--list` | off | List workflows, their triggers, and their jobs, then exit |
| `--job <id>` | none | Run only the named job by its job id |
| `--event <name>` | `pull_request` | Simulate a different trigger event (e.g. `push`) |
| `--workflow <path>` | auto-pick | Force a specific workflow file |
| `--keep-going` | off | Do not stop at the first failure |
| `--strict` | off | Count local-only (gitignored/untracked) failures as CI failures |
| `--allow-outside-clone` | off | Also run steps that would clone over an existing sibling checkout |
| `-v` / `--verbose` | off | Echo each command before running it |
| `-h` / `--help` | off | Print the embedded documentation and exit |

Exit status is `0` when every executed step passed and `1` otherwise; an unknown argument or a missing value returns `2` via the `err()` helper.

Sources: [local_ci.sh](scripts/local_ci.sh#L2032-L2071), [local_ci.sh](scripts/local_ci.sh#L2097-L2158)

### What It Reproduces — and What It Refuses to Guess

The runner is explicit about the boundary between a faithful replay and a host fact it cannot reproduce. It prints these limitations on startup rather than silently substituting a guessed value. The most important behaviors are summarized below.

| Aspect | Local behavior |
|--------|----------------|
| **Platform** | CI runs `ubuntu-latest`; local runs on the host. The *step set* is identical, the platform is not. `sudo apt-get install` is mapped to a local presence probe. |
| **GitHub context** | A step needing `${{ secrets.* }}`, `${{ inputs.* }}`, `${{ vars.* }}`, `${{ steps.* }}` or `${{ github.event.* }}` is **skipped with the reason printed**, never run with a guessed value. |
| **Secrets (real supply)** | `LOCAL_CI_SECRET_<NAME>=…` resolves `${{ secrets.<NAME> }}` to a real value; `LOCAL_CI_SECRETS="<NAME>,…"` reads each name from the ambient environment. Names are printed; values are masked to `***`. |
| **`uses:` actions** | Not executed. Toolchain setups become a version *assertion* against the local tool; checkout/cache/artifact are noted as no-ops; anything else is skipped by name. |
| **`strategy.matrix`** | Expanded as a cross product; `include` merges into matching combinations (or appends one); `exclude` drops matches. |
| **`continue-on-error: true`** | Failures are advisory locally, exactly as in CI. |
| **Cargo cross targets** | A `--target <triple>` step uses a rustup toolchain carrying *every* requested target; if none does, the step is skipped with the `rustup target add` remedy. A host with no rust toolchain at all is a missing **toolchain** and the step fails. |
| **`container:` jobs** | Run on the host toolchain, not the declared image. |

Sources: [local_ci.sh](scripts/local_ci.sh#L26-L56), [AGENTS.md](AGENTS.md#L197-L233)

A subtle but important local-only distinction: because CI checks out the *committed* tree while your checkout also has gitignored and untracked paths, a whole-tree command such as `dart analyze .` can fail on paths CI never sees. The runner reports such a failure as **local-only** rather than a CI failure — pass `--strict` to count it anyway.

Sources: [local_ci.sh](scripts/local_ci.sh#L2145-L2153), [AGENTS.md](AGENTS.md#L228-L233)

## The Publish-Gate Workflow (Registry Resolvability)

The workflow the local runner replays by default is `publish-gate.yml`, whose single job `registry-resolvable` checks every publishable package's exact `version:` string against pub.dev. "Resolvable" here is stricter than what `pub get` does for a dependency: the pubspec's exact version must exist in the registry's version list, and a package missing from the registry entirely is also a failure (the first-publish case). This closes the hole where a fleet version bump lands in every pubspec while the matching `dart pub publish` never ran, leaving consumers pinning `^X.Y.Z` unresolvable.

Sources: [publish-gate.yml](.github/workflows/publish-gate.yml#L1-L18), [publish-gate.yml](.github/workflows/publish-gate.yml#L46-L57)

### Trigger and Job Shape

The workflow runs on `push` to the default branch (`master`) and on `pull_request` touching any `pubspec.yaml` or the workflow itself. The job runs on `ubuntu-latest` with a 10-minute timeout and a per-ref concurrency group that cancels in-progress runs.

| Setting | Value |
|---------|-------|
| `push` branches | `[master]` (the repo's actual default branch) |
| `pull_request` paths | `**/pubspec.yaml`, `.github/workflows/publish-gate.yml` |
| `permissions` | `contents: read` |
| `runs-on` | `ubuntu-latest` |
| `timeout-minutes` | `10` |
| `concurrency` | `publish-gate-${{ github.ref }}`, `cancel-in-progress: true` |

Sources: [publish-gate.yml](.github/workflows/publish-gate.yml#L32-L54)

### TLS / CA-Bundle Recovery and Retry Classification

The registry step is a bare `python3` heredoc making HTTPS calls, so it defends itself against a host whose Python ships no usable CA bundle (the framework build: no `cafile`, no `certifi`), which otherwise makes every `urlopen` die with `SSL: CERTIFICATE_VERIFY_FAILED` — a *host fact*, not a repository failure. Before the loop it resolves a usable bundle in order: the ambient default context (which already honors an operator's `SSL_CERT_FILE` / `SSL_CERT_DIR`), then the `certifi` wheel, then well-known system bundles (macOS `/etc/ssl/cert.pem`, Homebrew OpenSSL, Linux `ca-certificates`). Only when none load does it fail — and then with the `SSL_CERT_FILE=…` remedy in the message instead of a raw TLS stacktrace. Forcing a bundle also clears a stale `SSL_CERT_DIR`, because OpenSSL merges both sources and a leftover value would keep contributing unrelated certs.

Sources: [publish-gate.yml](.github/workflows/publish-gate.yml#L20-L29), [publish-gate.yml](.github/workflows/publish-gate.yml#L109-L158)

The retry loop classifies failures before it sleeps: a certificate-verification failure is **not transient** and is reported on first occurrence, while genuinely transient blips — `SSLEOFError` / `SSLSyscallError` (a handshake truncated mid-negotiation), connect resets, DNS hiccups, timeouts, and 429/5xx — keep their backoff. A 404 is an immediate failure because it *is* the signal.

Sources: [publish-gate.yml](.github/workflows/publish-gate.yml#L160-L179), [publish-gate.yml](.github/workflows/publish-gate.yml#L200-L251)

## Pre-Publish Compile Verification

`scripts/prepublish_compile_gate.sh` builds the example app, which compiles the macOS plugin's Swift through the real Xcode toolchain and fails on any error. The subtlety is dependency resolution: the example resolves its fleet dependencies at `^<version>`, which pub.dev cannot satisfy *before this very publish*. The gate therefore injects **transient dev-mode `path:` overrides**, builds, and then **restores** `example/pubspec.yaml` and `example/pubspec.lock` via a `trap … EXIT` — so the working tree stays publish-clean on both the success and the failure path.

Sources: [prepublish_compile_gate.sh](scripts/prepublish_compile_gate.sh#L1-L19), [prepublish_compile_gate.sh](scripts/prepublish_compile_gate.sh#L37-L41)

### Step-by-Step Flow

```mermaid
flowchart LR
    A["cd example/"] --> B{"main.dart &<br/>macos/ present?"}
    B -->|"no"| F["exit 1<br/>(gate cannot run)"]
    B -->|"yes"| C["Verify sibling<br/>checkouts exist"]
    C -->|"missing"| G["exit 1<br/>(named missing deps)"]
    C -->|"ok"| D["Inject path overrides<br/>(keep existing entries)"]
    D --> E["flutter build macos<br/>--release"]
    E --> H{"build ok?"}
    H -->|"no"| I["trap restore<br/>then fail"]
    H -->|"yes"| J["trap restore<br/>then pass"]
```

The gate first hard-fails if the example app or its `macos/` target is missing, then verifies every sibling checkout named in `PAIRS` resolves to a real `pubspec.yaml` — a missing sibling is a hard error, never a compile against an unverifiable resolution. The `PAIRS` array maps each fleet package to its path relative to `example/`, spanning both this repo's own federated subpackages and the sibling `zuraffa_permissions` checkout one level up.

Sources: [prepublish_compile_gate.sh](scripts/prepublish_compile_gate.sh#L21-L35), [prepublish_compile_gate.sh](scripts/prepublish_compile_gate.sh#L43-L50)

### The Injection Injector: Idempotent by Design

The injection is done by an embedded Python program that reads the `dependency_overrides:` section line-by-line. It **keeps the section's existing entries** (the fleet `xml` pin and any committed sibling overrides) and only appends the pairs the section does *not* already carry. This idempotence is not cosmetic: an earlier version appended every `PAIR` unconditionally, so a pubspec that already overrode the `zuraffa_permissions` siblings ended up listing those keys twice, and the pub tooling crashed parsing the pubspec (`Duplicate mapping key`) *before any Swift compiled* — aborting a fleet publish mid-resume.

The before/after table below contrasts the defective behavior with the corrected, deduplicated injection.

| Scenario | Defective injector (issue #20) | Corrected injector |
|----------|-------------------------------|--------------------|
| Key already overridden in the section | Re-appends it → **duplicate mapping key**, pub crash | Skips it; the committed entry survives exactly once |
| Key absent from the section | Appends it | Appends it (unchanged) |
| Re-run on resume | Re-appends injected pairs again | Idempotent — second run changes nothing |
| Section has no `dependency_overrides:` | — | Creates the section and appends every pair |

Sources: [prepublish_compile_gate.sh](scripts/prepublish_compile_gate.sh#L51-L74), [prepublish_compile_gate_test.dart](test/unit/prepublish_compile_gate_test.dart#L1-L7)

## The Unit Harness That Keeps Both Gates Honest

Because the gates are shell scripts with embedded Python, the tests can neither import them nor afford to run them for real (the registry check needs the network; the compile gate needs Xcode). The harnesses resolve this by **extracting the committed scripts' own fragments verbatim** and exercising those against fixtures — a static-pin-plus-black-box pattern mirrored from the canonical forklift harness.

Sources: [test_local_ci_script_test.dart](test/unit/test_local_ci_script_test.dart#L1-L11), [prepublish_compile_gate_test.dart](test/unit/prepublish_compile_gate_test.dart#L8-L15)

### Local CI Harness Coverage

`test_local_ci_script_test.dart` combines cheap static pins (the gate exists and is owner-executable, it passes `bash -n`, `AGENTS.md` carries the rollout block) with black-box `--plan` / `--list` runs that parse the real workflow but execute nothing — keeping the suite fast and network-free. It also extracts the workflow's registry heredoc to prove the CA-bundle recovery and the `_is_transient` classification behave correctly, dedenting the heredoc body so the extracted snippet is a runnable top-level Python file.

| Test | What it pins |
|------|--------------|
| Gate exists + executable bit | The merge gate is invoked as `./scripts/local_ci.sh` |
| `bash -n` syntax check | The committed script parses |
| `--plan` names the workflow & step | The runner mirrors `publish-gate.yml` and executes nothing |
| Missing `--workflow` path | Fails with a named `workflow not found` error |
| `AGENTS.md` rollout block | Documents the gate and names the canonical copy |
| CA-bundle recovery (issue #18) | Recovers a bundle or names the `SSL_CERT_FILE` remedy; never a raw traceback |
| Push trigger targets default branch (issue #23) | The `push` list matches `origin/HEAD`, not a nonexistent `main` |
| `_is_transient` classification (issue #23) | Cert-verify is non-transient; EOF/timeout/DNS keep their retry |

Sources: [test_local_ci_script_test.dart](test/unit/test_local_ci_script_test.dart#L144-L232), [test_local_ci_script_test.dart](test/unit/test_local_ci_script_test.dart#L242-L559)

### Compile-Gate Harness Coverage

`prepublish_compile_gate_test.dart` extracts the gate's `PAIRS` array and its injection Python verbatim, then lays out a fixture tree exactly as the fleet publish run did — the repo clone named `zuraffa_notifications` with the `zuraffa_permissions` checkout as its sibling — copying the *committed* example pubspec in verbatim so the fixture reproduces the real collision rather than a lookalike. It then proves deduplication, the empty-section case, idempotence on resume, and pins its own `overridePath` / `overrideKeys` reader instruments against the shapes that used to misdirect them.

| Test | What it proves |
|------|----------------|
| No duplicate override (issue #20) | Merged section carries each key once; `xml: 7.1.0` survives; missing siblings still injected |
| Empty section | Every `PAIR` lands when nothing pre-exists |
| Idempotent re-run | Second injection equals the first (fleet resume safety) |
| `overridePath` group | Reads paths only inside the section; section-final key does not read past bounds |

Sources: [prepublish_compile_gate_test.dart](test/unit/prepublish_compile_gate_test.dart#L202-L382)

A shared contract across both harnesses: `python3` is **not** a declared dependency of the unit suite, so a missing interpreter is a *visible skip* (`markTestSkipped`) rather than a crash — and the guard catches the `ProcessException` that `Process.runSync` throws when the binary is absent, instead of letting an uncaught call take down the suite.

Sources: [prepublish_compile_gate_test.dart](test/unit/prepublish_compile_gate_test.dart#L147-L173), [test_local_ci_script_test.dart](test/unit/test_local_ci_script_test.dart#L286-L303)

## Troubleshooting Guide

| Symptom | Likely cause | Resolution |
|---------|--------------|------------|
| A local step is **skipped** with a `${{ … }}` reason | The step needs GitHub context absent locally | Supply the value for real via `LOCAL_CI_SECRET_<NAME>=…` or `LOCAL_CI_SECRETS`, or accept the skip |
| `no usable CA bundle` / `SSL: CERTIFICATE_VERIFY_FAILED` | The host Python has no verifiable CA bundle | Re-run with `SSL_CERT_FILE=/etc/ssl/cert.pem`, install `certifi`, or install OS `ca-certificates` |
| A whole-tree command fails only on untracked paths | Local-only paths CI never checks out | Reported as local-only; pass `--strict` to count it as a CI failure |
| Compile gate: `missing sibling checkouts for: …` | A fleet sibling repo is not checked out next to the clone | Check out the named sibling at the expected relative path |
| Compile gate: `Duplicate mapping key` | A stale/hand-edited injector re-appending overrides | Use the committed gate; the corrected injector deduplicates and is idempotent |
| `prepublish_compile_gate: example app or its macos/ target missing` | Ran outside a complete checkout | Run from the repo root with `example/macos/` present |

Sources: [local_ci.sh](scripts/local_ci.sh#L26-L56), [publish-gate.yml](.github/workflows/publish-gate.yml#L146-L158), [prepublish_compile_gate.sh](scripts/prepublish_compile_gate.sh#L21-L50)

## Where to Go Next

Having verified locally, the natural progression is to run the example across platforms, then align macOS signing, and finally understand the release automation that consumes these gates:

- [Running the Cross-Platform Example Application](6-running-the-cross-platform-example-application) — exercise the app the compile gate builds.
- [macOS Local Code Signing and Framework Team-ID Alignment](8-macos-local-code-signing-and-framework-team-id-alignment) — the signing counterpart to the compile gate.
- [Fleet Mono-Versioning and Pub Registry Resolvability Gate](22-fleet-mono-versioning-and-pub-registry-resolvability-gate) — the policy behind the registry check this page replays.
- [Test Suite Architecture and Concurrency Controls](23-test-suite-architecture-and-concurrency-controls) — how the harnesses on this page fit the wider suite and its `-j 2` cap.