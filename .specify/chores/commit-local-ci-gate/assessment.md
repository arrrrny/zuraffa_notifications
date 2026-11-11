# Chore Assessment: commit the fleet gate scripts/local_ci.sh

- **Slug**: commit-local-ci-gate
- **Created**: 2026-11-11
- **Source**: https://github.com/arrrrny/zuraffa_notifications/issues/16 (fetched via `gh issue view`; allowlisted host)
- **Verdict**: in scope
- **Size**: small

## Report (verbatim or summarized)

Issue #16 (labels: `chore`): the pool's merge task for PR #15 is blocked because
this repo has **no committed `scripts/local_ci.sh`** (no `scripts/` directory at
all) while it does carry a `pull_request` workflow (`publish-gate.yml`), so the
private-repo merge gate is unverifiable. Task list:

1. Install the canonical fleet gate from a forklift checkout via
   `scripts/rollout-local-ci.sh` (never hand-roll a substitute).
2. Commit `scripts/local_ci.sh` with the executable bit.
3. If the repo carries Dart tests, mirror the canonical gate's unit harness
   pattern (`test/unit/test_local_ci_script_test.dart` in forklift).
4. If the repo knows its gate is slow, declare the budget header
   (`# gate-timeout: <seconds>`).
5. Verify the gate runs on this repo's default branch head and report the verdict.

## Summary

Install the byte-identical canonical fleet merge gate (`scripts/local_ci.sh`,
from `arrrrny/forklift` master) into this repo, document it in `AGENTS.md` via
the rollout script's own marked block, and add a repo-appropriate unit harness
that keeps the gate honest — tooling/maintenance, not a bug fix or a feature.

## Constitution Check

No `.specify/constitution.md` exists in this repo — nothing to violate. The
governing rules come from the repo's `AGENTS.md` (misfire rule, `/tmp` clone
rule, test-concurrency cap `dart test -j 2`) and the fleet guardrails in the
work order: the committed gate must be the canonical copy, not a variant.

## Affected Paths

- `scripts/local_ci.sh` — new; canonical gate copied by `rollout-local-ci.sh`
  (executable bit set by the script itself).
- `AGENTS.md` — the rollout script appends/refreshes its marked
  `<!-- local-ci:begin -->` block (fleet convention: the script is the block's
  only owner).
- `test/unit/test_local_ci_script_test.dart` — new; mirrored harness pattern
  (the repo's tests are flat under `test/`, so a `test/unit/` subdir joins the
  default `dart test` run automatically — there is no `dart_test.yaml` paths
  allowlist here to update).
- `.specify/chores/commit-local-ci-gate/assessment.md` — this file (process
  record; the repo has no `.specify/` tree yet).

## Proposed Approach

**Preferred**: run the canonical installer from a forklift checkout scoped to
this clone — `DEV_ROOT=/tmp scripts/rollout-local-ci.sh --apply --only
issue-16-e51e507d-2157-4338-8a7b-5063c8997d0a` — which copies the gate,
`chmod +x`es it, and writes the `AGENTS.md` block in one idempotent pass. TDD
order: write the mirrored harness FIRST, show it red (gate absent), install,
show it green. Then verify the gate end-to-end with a real run
(`./scripts/local_ci.sh`) on the default-branch head.

**Item 4 (gate-timeout header)**: does not apply. The canonical gate carries no
`# gate-timeout` header mechanism (grep over `arrrrny/forklift` master:
`scripts/`, `docs/forklift-scripts.md` — zero hits), and this repo's gate is not
slow: `publish-gate.yml` is one python step checking pubspec versions against
pub.dev with bounded retries (3 × ≤30 s per package, 5 publishable packages;
`example/` is `publish_to: none` and skipped). Adding an unsupported header
would mean hand-editing the canonical gate — exactly what the issue forbids.

**Alternatives**:
- Hand-copy the gate from the forklift checkout without the rollout script —
  rejected: the issue explicitly names the installer, and the script also owns
  the `AGENTS.md` block byte-for-byte.

**Verification to run**:
- `dart test -j 2` (whole suite, concurrency-capped per AGENTS.md) with the new
  harness green.
- `bash -n scripts/local_ci.sh` (syntax) — the harness runs this itself.
- Real gate run `./scripts/local_ci.sh` on the branch head; report the verdict
  honestly (the publish gate may legitimately be red while 7.4.0 is not yet on
  pub.dev — that red is the gate doing its job, and it is exactly the condition
  blocking `Merge PR #15`).

## Risks & Considerations

- The gate mirrors a network-dependent step (pub.dev API); a local run can fail
  transiently — retries are built into the workflow step itself.
- `dart format .` on a repo never formatted by it could touch unrelated files —
  check the diff and revert any drive-by formatting (only the new harness is
  expected to need formatting).
- Local build must resolve against **published** packages: the work-order rule
  deletes `dependency_overrides:` (sibling `path:` entries) before the first
  `pub get`; that edit is clone-local and must NOT ship in the PR.
- Blast radius: additive only (new files + one marked `AGENTS.md` block); no
  source, no generated files, no version bumps.

## Open Questions

- None. The issue is fully prescriptive; scope is the smallest reading of its
  five items.
