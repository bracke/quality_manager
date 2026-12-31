# Quality Manager

Use compiled Ada tools for automation. Do not create or run scripts.
See [agent instructions](AGENTS.md) and [assessment requirements](docs/phase12/automatic-assessments.md).

For interactive Bash completion, build the Ada helper with
`alr exec -- gprbuild -P completion.gpr`. From the checkout root, register
it in the current Bash session with `complete -C "$PWD/bin/qm_complete" quality-manager`.
The helper receives the command name, current word and preceding word.
Check it directly with `bin/qm_complete quality-manager m --format` (prints
`markdown`) and `bin/qm_complete quality-manager READ --config` (lists matching files).
The helper replaces the previously sourced completion file.

Quality Manager coordinates Ada Quality measurement, Ada Quality Summary
portfolio reporting, Improve remediation plans, and model_runner native task
execution. It owns durable scheduling and workflow state; it does not replace
the evidence, approval, publication, or workspace semantics of those systems.

The implementation currently includes the Phase 1 foundation, durable Phase 2
storage and recovery, Phase 3 quality/planning adapters, Phase 5 native
execution integration, Phase 6 independent verification, and Phase 7 durable
maintenance scheduling, Phase 8 improvement campaigns, Phase 9 release
qualification, and Phase 10 operational control. The model_runner path in
`config/quality-manager.toml`
must identify an implementation of `headless-work-v1`.
The same configuration explicitly selects Improve's executable, configuration file,
and Improve-owned state database; remediation planning binds `--run` to the
assessment selected by the coordinator.

```sh
alr -n build
./bin/quality-manager doctor
./bin/quality-manager --format json doctor
./bin/quality-manager maintenance --dry-run
./bin/quality-manager daemon --once --dry-run
./bin/quality-manager --format json status
./bin/quality-manager queue
./bin/quality-manager recover
./bin/quality-manager approvals
alr test
```

`doctor` performs a live, read-only model_runner capability handshake. Native
execution and conflict-free integration are exact-identity, leased, journaled,
and restart-safe. A native completion is not accepted until fresh Ada Quality
evidence, exact Improve verification, and an explicit regression comparison all
pass. Autonomous approval uses Improve's atomic revision-and-content-qualified
contract; coordinator authorization must still match the exact plan, policy, action, and lifetime.

Phase 7 adds a restart-reconstructible priority scheduler and one-shot/daemon
maintenance entry points. Enabled projects receive independent durable cycles;
assessment work is committed before it becomes visible to workers. Workers
revalidate the exact plan, journal the check, retain its durable assessment ID,
and reject incomplete or mismatched evidence. Complete assessments with
violations create an exact-run Improve plan and durable remediation work in
`Awaiting_Approval`; maintenance does not bypass approval or publish it.
Disabled or ineligible projects cannot stop unrelated portfolio work.

Phase 8 adds revisioned improvement campaigns. Campaign definitions use
`schemas/campaign-v1.schema.json`, bind qualified projects and baseline
assessments, retain historical target records, enforce work budgets, and emit
versioned progress JSON. Compatible active work is shared by global
remediation identity while every campaign retains independent target evidence.

Phase 9 adds immutable release candidate generations and qualification evidence.
Qualification requires exact identity alignment, all 33 indicators complete and
passing, two independent clean validation builds with identical artifact manifests,
AUnit, explicit applicable proof evidence, release checks,
and at least 90% production-line coverage. `release-create` supports the initial
`release` profile and binds the candidate to Ada Quality's current source,
policy, and toolchain plan. `release-qualify` obtains a fresh assessment and
runs the journaled local gates, revalidates source identity afterward, and uses
the authorized maintenance dispatcher to remediate and requalify a failing
candidate within its configured budget. Evidence is stored in bounded chunks and exports
are accepted only after the canonical SHA-256 bundle digest is revalidated.

Release candidates must commit an explicit `quality-manager-release.json` inventory
of the GPR project, required artifacts, and applicable proof units. Qualification
requires a pristine working tree, including ignored and untracked files, and runs
builds, tests, and proof in two private checkouts of the candidate commit. With
`dry_run = true`, release qualification reports a read-only preflight against
existing coordinator storage. See `schemas/release-inventory-v1.schema.json`.
The CLI `--dry-run` flag also forces this preflight for `release-qualify`.
Configured qualification renews its coordinator lease throughout assessments,
local checks, and remediation. Each external command checks the current fencing
generation; ownership loss cancels running commands and leaves their journals
for recovery. Candidate observation also uses the durable assessment journal.
Workspace source scans include newly added files. Generated source inputs must
be declared as `generated_source` artifacts and participate in reproducibility.

After repairing a failed qualification environment, use `release-retry ID TOKEN`
with a new operator authorization token. Normal qualification and recovery reuse
the existing attempt; retries retain the previous failure and cannot replace an
active attempt. Retry authorization covers qualification only. Exported evidence
uses `schemas/release-evidence-v2.schema.json`, identifies the measurement origins,
and resolves the durable remediation chain before qualification or export.

Phase 10 exposes read-only status, queue, approval, history, event, and recovery
views in terminal, JSON, and Markdown formats. Administrative `approve` and
`reject` commands import a versioned decision record conforming to
`schemas/approval-decision-v1.schema.json`; the command and record decision must
match. An interrupted assessment-only maintenance operation can be adopted through
`reconcile-assessment OPERATION RUN`, which verifies the exact persisted intent.
Release observations without a durable run identity stop in `Needs_Intervention`.
Campaign and release lifecycle commands are listed by `quality-manager help`.
See `docs/quality-manager.1` for the operator reference.

Release exports can be accompanied by deterministic CycloneDX SBOMs and detached Ed25519 signatures. Use
`release-sbom`, `release-keygen`, `release-sign`, and `release-verify`; the signing key remains outside coordinator
state. Deployment units, backup/restore instructions, and a repeatable recovery exercise are documented in
`deploy/systemd/`, `docs/operations.md`, and `docs/disaster-recovery-drill.md`.

The previous Phase 11 stabilization record reports the 26-test AUnit suite, warnings-as-errors
validation, and all 33 release-profile indicators. Real maintenance, campaign,
and release-qualification records are complete. The exact committed candidate
was qualified by a 33-indicator assessment and an integrity-checked evidence bundle.
Its production coverage was 8,070/8,963 lines (90.04%). These historical results do
not qualify subsequent changes. See `docs/release-checklist.md` and
`docs/implementation-status.md`.
