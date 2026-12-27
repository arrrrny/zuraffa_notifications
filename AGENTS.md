<!-- fleet-agents-pointer:begin -->
# ⚠️ FLEET RULES — LOAD ~/.agents/AGENTS.md FIRST

Before applying any rule in this file, load and follow `~/.agents/AGENTS.md`
— the fleet-level rules file every machine carries (synced from
`arrrrny/skills`, the single source of truth, by `sync-skills` inside
`kimi-code-update`, 3x/day). It owns the fleet-wide HARD RULES: the
skills-sync rule (every merge-PR task must check the repo's exposed skills —
create or update them on exported-behavior changes — and auto-PR them to
`arrrrny/skills`), the English-only response rule, the GitHub account
spelling (`arrrrny` = a + exactly 4 r's + ny), and the machine bootstrap
contract (`arrrrny/scripts` + `arrrrny/skills`). Future fleet-wide rule
changes are made ONCE in that file — never by editing every repo. Where this
file and the fleet file disagree, the fleet file wins unless this file is
MORE restrictive for this repo.
<!-- fleet-agents-pointer:end -->
# AGENTS.md

<!-- misfire-rule:begin -->
## ZURAFFA MISFIRE RULE (HARD, NON-NEGOTIABLE — HARDCODED TOP RULE)

**On ANY misfire (test failure, compilation error, runtime crash, unexpected output) related to zuraffa:**

1. **STOP IMMEDIATELY** on the first misfire.
2. **Report the issue** to zuraffa GitHub (`arrrrny/zuraffa`) with: the command that failed, expected vs actual output, and root cause.
3. **Continue with a workaround** to make the task pass (e.g., skip the failing test, use an alternative approach, or mock the failing component).
4. **Track the workaround rigidly** in the git-tracked `.workarounds/<slug>/workaround.md` folder (prefer `/skill:speckit-workaround-record`) with **why** (the misfire + root cause), **what** (exact files, lines, symbols, or skipped tests changed), the **opened GitHub issue link**, the **proper implementation plan**, and **exit criteria** — AND add an inline `WORKAROUND(<slug>): <issue-url> — .workarounds/<slug>/workaround.md` comment at every workaround site in the code.

**On ANY misfire related to the repo itself (not zuraffa):**

1. **STOP IMMEDIATELY** on the first misfire.
2. **Report the issue** to the repo's GitHub with full details.
3. **Continue with a workaround** to make the task pass.
4. **Track the workaround rigidly** in the git-tracked `.workarounds/<slug>/workaround.md` folder (prefer `/skill:speckit-workaround-record`) with **why**, **what**, the **opened GitHub issue link**, the **proper implementation plan**, and **exit criteria** — AND add an inline `WORKAROUND(<slug>): <issue-url> — .workarounds/<slug>/workaround.md` comment at every workaround site in the code.

When the upstream/tracking issue is resolved, remove the workaround and land the proper implementation with `/skill:workaround-whole <slug>`.

This rule takes precedence over all other rules. Never skip a misfire, rationalize it away, or leave an untracked workaround in code.
<!-- misfire-rule:end -->

<!-- pool-pr:begin -->
## The forklift pool owns the PR — never merge a pull request yourself

Every pull request in these repos is reviewed by the **forklift pool**
(`arrrrny/forklift` — the local PR-review pipeline). It mints three tasks, in
this order, and that chain is the only sanctioned way from "PR opened" to "PR
merged":

1. `PR review <repo>#<n>` — the automated review; it posts its actionable
   findings on the PR.
2. `Apply review fixes <repo>#<n>` — one fixes round, pushed onto the PR's
   branch.
3. `Merge PR <repo>#<n>` — the merge itself; the task refuses while reviewer
   findings are still unaddressed.

**Never merge or close a PR by hand, and never merge one because it "looks
finished".** A hand merge lands the code while findings are still open: the
pool's fixes task is then killed by its closed-PR guard — the dispatcher log
says `…#<n> is closed — cancelled, no agent started` — and every finding the
review posted is dropped with nobody to own it. That is not a review, it is a
race the pipeline cannot win.

**Wait for the pool, and read the pool for the state.** The three task rows are
the truth; the PR page is not:

```bash
# the pool's board — loopback, IPv4-only (never `localhost`)
curl -s http://127.0.0.1:8888/tasks \
  | jq -r '.[] | select(.title | test("PR review|Apply review fixes|Merge PR")) \
          | [.title, .status, .id] | @tsv'
```

One row per stage. `status` is one of `queued`, `running`, `done`, `failed`,
`needsInput`, `cancelled`, `paused`. The PR is done when the
`Merge PR <repo>#<n>` row reads `done`. A fixes row that reads `failed` or
`cancelled` means the PR was **not** reviewed-and-fixed: read the row's
`errorMessage`, fix the cause, and let the pipeline requeue it (relabelling a
failed task requeues it in the same call — `POST /tasks/<id>/label`).

**An agent can simply wait for the whole process** — poll the board above until
the `Merge PR` row is terminal. Everything else is the pool's job: it drives
the review, the fixes round and the merge.
<!-- pool-pr:end -->

<!-- dependency-rule:begin -->
## Waiting is a status: `locked`. Declare dependencies, never busy-wait

Some work cannot start until other work lands. The pool models that wait as a
**status**, not as a retry loop: a task whose declared dependencies have not
departed their last stops sits in **`locked`**. It is born locked when the hold
already exists at mint, and the pool's 30s dependency sweep locks it otherwise,
storing the hold reason (`dependency lock: …`) on the row.

The lock is structural: the claim CAS wins **`queued`** rows only, so **no agent
decision, no force-start marker and no settings row can put a locked row on a
lane**. Only two things move it:

- the sweep's release (`locked -> queued`), one cycle after the dependency
  departs its last stop;
- the operator's `POST /tasks/<id>/dependencies` — an **empty list clears the
  set and releases at once**.

So never try to "just start" a locked task, and never cancel one because it
looks stuck: waiting is the pool's decision, and the row is doing exactly what
it was told.

**Declare the dependency at issue time.** An issue body line

```
Depends on: owner/repo#123
```

(or `./ingest.sh --depends-on "owner/repo#123, owner/other#9"`, or
`dependencies` on `POST /tasks`) makes the minted task **born locked** — no
window where an agent can claim work whose prerequisite is not in yet. If you
file an issue that unblocks another, say so in the blocker's body and in the
dependent's `Depends on:` line.

## Fix it once, at the package level

**We own this ecosystem.** A defect in a shared package is fixed **in the
package**, once — not patched around in each consumer. If `zuraffa_*` needs a
capability, the capability lands in the framework package; if a bug reproduces
in a base package, the fix belongs there and the dependents simply consume the
release.

This is not a preference, it is the rule:

- a fix that only lands in one app is an incomplete fix — port it down to the
  package that owns the behaviour;
- when a change spans repos, declare the dependency (`Depends on:`) so the
  consumer's task is `locked` until the package's PR merges — the dependency
  rule is exactly the orchestration for "solve it once, at the layer that owns
  it".
<!-- dependency-rule:end -->

<!-- tmp-clone:begin -->
## Work in a `/tmp` clone — never in `~/Developer`

Every piece of work on a PR or an issue happens in its own clone under `/tmp`,
and that clone dies with the task:

```bash
git clone https://github.com/<owner>/<repo>.git /tmp/<repo>-<pr-or-issue>
```

Never clone into `~/Developer`, and never clone into the forklift checkout —
a bare repo slug as the clone target is how a stray checkout ends up inside the
repo root, and a clone left behind in `~/Developer` is indistinguishable from
the primary checkout. The pool's lanes already mint their clones this way
(`/tmp/fix-pr-<n>`, `/tmp/review-pr-<n>`, `/tmp/issue-<n>`, …) and remove them
when the task settles.
<!-- tmp-clone:end -->

<!-- test-concurrency:begin -->
## Test concurrency (fleet guard)

Cap test concurrency at **2** — one un-capped `flutter test` fan starved the
shared host's services once (load 260; arrrrny/forklift#176).

There is **no config-file knob for `flutter test`**: it ignores
`dart_test.yaml` entirely (its only test-config file is
`flutter_test_config.dart`, an execution hook), so the flag is the only
lever — and it must be passed every time:

```sh
flutter test --concurrency=2
dart test -j 2
```

A repo whose `dart_test.yaml` carries `concurrency: 2` already defaults to it
for `dart test`; pass the flag anyway when you override it, and never raise
the number on a host that also runs the forklift pool. CI carries the same
flags in `.github/workflows`.
<!-- test-concurrency:end -->

<!-- local-ci:begin -->
## Running CI locally — `scripts/local_ci.sh`

GitHub Actions is billing-blocked on our private repos: every workflow run ends in
~3s with **zero steps executed**. Since #1185 those workflows are **parked**
(triggers reduced to `workflow_dispatch`, the files kept), so the billing-blocked
red X is no longer reported on PRs — there is no permanently-red check to ignore.
Run the same gate locally instead:

```bash
./scripts/local_ci.sh              # every job of the pull_request workflow
./scripts/local_ci.sh --plan       # print every step that would run, run nothing
./scripts/local_ci.sh --list       # workflows, triggers and jobs in this repo
./scripts/local_ci.sh --job <id>   # one job only (repeatable)
./scripts/local_ci.sh --event push # simulate the push-triggered workflow
./scripts/local_ci.sh --keep-going # do not stop at the first failing job
./scripts/local_ci.sh --optimal    # pick --parallel from this machine
./scripts/local_ci.sh --json       # machine-readable report
```

`scripts/local_ci.sh` is a thin bash adapter over the fleet's CI engine,
`zuraffa_ci` (arrrrny/zuraffa_ci). It resolves the engine, sources
`scripts/zci_engine.sh` (the activation contract; `ZURAFFA_CI_VERSION` is pinned
`^1.5.7` in the adapter), activates the pin when the global engine does not
satisfy it, and execs `zuraffa_ci:local_ci` with every argument unchanged. The
engine reads `.github/workflows/*` at run time and executes that workflow's jobs
and steps in order, so it cannot drift from CI — it is not a second copy of the
gate. Exit codes: `0` pass, `1` a step failed, `2` configuration/usage error,
`3` inconclusive (every matching job was off-platform), `4` a step was killed by
the idle watchdog or the run aborted on disk space.

Long steps: wrap them with `zci run --status <path> --log <path> -- <cmd...>`
and poll `zci status --status-file <path> [--json]` instead of `ps` +
log-byte loops. `aliveQuiet` (silent, CPU advancing) is working, not hung;
only `suspectedHang` (silent, flat CPU) is the hang shape. A sharded mutation
sweep is read with `zci sweep-progress <measure-dir> [--json]`.

The engine's full behavior and limitations (Linux/`apt` mapping, `uses:`
actions, off-platform jobs, matrix expansion, cargo cross targets, host
preflight, idle hang, destructive-cache guard, secrets) are documented in the
`zuraffa_ci` package and at `docs/forklift-scripts.md`.

Canonical copy: `arrrrny/forklift` → `scripts/local_ci.sh` (the fleet thin
adapter over `zuraffa_ci`; reference: `docs/forklift-scripts.md`).
<!-- local-ci:end -->

<!-- api-check-budget:begin -->
## The api golden gate runs with a >= 600s budget and progress

`scripts/api_check.sh` checks every committed `api.txt` golden (the same job
`.github/workflows/test.yml` runs) with a per-member budget that cannot be set
below 600 seconds and a heartbeat line every 30s, so a slow analysis is never
mistaken for a hang. Issue #51: a 240s step cap killed
`dart run api_summary --check` on a loaded host (exit 124) and the golden was
only verified by a retried run at a larger budget.

- `./scripts/api_check.sh` — every member with an `api.txt`.
- `./scripts/api_check.sh packages/zuraffa_notifications` — one member.
- `API_CHECK_TIMEOUT=900 ./scripts/api_check.sh` — a larger budget (never smaller than 600).
- If you must wrap it in a host timeout, budget the WHOLE run, not one member:
  `scripts/bounded-command.sh --timeout 1500 -- ./scripts/api_check.sh`
  — never re-introduce a 240s cap around the api check.
<!-- api-check-budget:end -->

<!-- dependency-bump-rule:begin -->
## Publishing without a dependency bump is a no-op — file the upgrade chore

Before any release, resolve the lockfile and align the DECLARED constraints to
what actually resolved. The lockfile is what ships: a `pubspec.yaml` saying
`^7.3.8` next to a resolved `7.4.2` only guarantees the next machine resolves
to something else, so the release you just cut is not the release anyone else
gets.

```bash
rm -f pubspec.lock
dart pub get                     # or `flutter pub get` for an app
# then set every caret constraint to the version the resolver picked
```

**Then look at what is still held back.** `dart pub outdated` (or
`flutter pub outdated`) lists every package whose declared constraint refuses
an available upgrade — the canonical example is `google_fonts` sitting on
`8.2.1` while `9.0.0` is out. Those are the upgrades this release did NOT take.

**The rule:** when a package could be upgraded but was not bumped
automatically, the publish **continues as normal** — do not block the release
on it — and you MUST file a GitHub chore issue for the available upgrades.
A publish that silently leaves upgrades on the table is not a smaller publish;
it is a publish nobody knows is stale. File the issue with the package names,
the current and available versions, and whether the constraint or a transitive
pin is what holds it.

Two corollaries worth remembering:

- **A `dart pub upgrade` that changes nothing is a signal, not a success.**
  If the constraint blocks the upgrade, bumping the constraint is the fix —
  and that is exactly the chore issue above.
- **Transitive holds are still chore material.** A package held only because
  a dependency pins it is not this repo's constraint to widen, but it is still
  an available upgrade a human should decide on.

This applies to every Dart/Flutter repo in the fleet. A repo whose publish
flow already runs the lockfile dance (see each repo's `PUBLISH.md`) still owes
the chore issue for whatever `pub outdated` reports.
<!-- dependency-bump-rule:end -->
