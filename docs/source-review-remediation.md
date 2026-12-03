# Source Review Remediation

This record closes the seven findings from the 23 November 2026 source-level review of commit `51c9d51`. Each
correction is independently exercised by AUnit and remains subject to the normal release gate.

## F-01 — Clean reproducible builds

`Quality_Manager.Reproducibility` prepares two independent source-only workspaces. Release validation builds each
workspace once, requires generated artifacts, and compares canonical path-and-SHA-256 manifests. The fixture can
emit workspace-dependent artifacts and qualification rejects them.

## F-02 — Durable execution attempts

Attempt records now carry a positive sequence number. Native operation identities are derived from the dispatch and
attempt number, validated when read, and retained across restart. The dispatcher requeues a failed execution only
within the configured budget. A three-attempt test restarts the store twice and observes three distinct operations.

## F-03 — Final source identity

Local checks capture an authored-source manifest before execution and recompute it afterward. They also recheck
`HEAD` and tracked-tree cleanliness. Qualification then obtains a second authoritative assessment. A successful test
command that edits an Ada body is rejected.

## F-04 — Explicit proof evidence

Applicable proof selects the project explicitly and runs GNATprove in prove mode at level 2 with checks and warnings
as errors. Qualification requires a bounded report containing the expected analyzed-unit and proved-obligation
summary; a zero exit without that evidence fails.

## F-05 — Non-mutating dry-run

Maintenance dry-run skips leases, recovery, project observations, cycles, work, and upstream mutation. Tests compare
a digest of every logical record before and after matched and unmatched dry-runs.

## F-06 — Release remediation loop

Configured non-dry qualification now uses the shared authorized maintenance dispatcher. A failing candidate may be
planned, published, executed, integrated, reassessed, promoted to a new immutable generation, and requalified until
its budget is exhausted. Missing approval remains a blocking result. The end-to-end fixture proves both paths.

## F-07 — Assessment-only recovery

Abbreviated assessment recovery is accepted only for the reserved `__assessment__` work shape with no Improve
identity. Published remediation work must pass the complete native, Improve, regression, and freshness predicate.

Release requires `alr test`, forced validation, applicable GNATprove, GNATdoc, and at least 90% complete production
line coverage. No finding changes authorization policy or permits a coding agent to certify its own result.

## Follow-up review of `1e66d9f` — N-01 through N-06

Release workspaces now use 256 bits of OS entropy and Hostkit's atomic private-directory creation. A synced ownership
marker binds the operation, full path, filesystem identity, and directory generation. Cleanup checks privacy and the
marker immediately before Hostkit's descriptor-anchored, no-follow recursive deletion. Predictable old paths are
never cleaned or reused. A crash may leave a private directory behind; its marker must be validated before cleanup.

Qualification creates two independent Git clones without local hardlinks and checks out the requested candidate
commit in each. Builds, tests, and proof run there. The original project must be pristine, including untracked and
ignored entries, before assessments and after qualification. Source manifests compare every original file against
both copies after execution, including authored files in `obj`, `bin`, or `lib`. Unsupported links, submodule content
that cannot be reconstructed, and mismatched source fail closed. Use a fresh checkout for release qualification.

`dry_run = true` opens existing coordinator storage read-only and performs a release preflight. It reads the candidate
and release inventory and reports the expected operations. It does not initialize storage, acquire a lease, invoke an
upstream adapter, build, test, prove, remediate, or persist evidence. A missing database or release remains an error.

The Git argument vector in candidate observation is local to each invocation. A two-cycle regression makes the first
replacement candidate fail its local gates, then checks that the next observation reaches the explicit pending-new-
candidate result. The fixture rejects any accumulated `rev-parse` arguments. This exercises repeated observation;
multiple successful consecutive remediation generations remain an additional integration qualification case.

Every candidate must commit `quality-manager-release.json`, conforming to `schemas/release-inventory-v1.schema.json`.
It selects the GPR project, required artifact files, artifact categories, and applicable proof units and report paths.
Generated sources, libraries, executables, and distributables are compared by relative path and SHA-256 regardless
of directory. Only explicitly declared intermediate files are omitted. Missing required files, duplicates, unsafe
paths, unknown schemas, and an empty required artifact set are errors. Release creation includes the inventory digest
in its configuration identity; local-check evidence records the inventory, source, and both artifact digests.

Applicable proof removes previous declared reports in the private copy and invokes GNATprove with the declared
project and unit inventory. Fresh per-unit `.spark` JSON must report completed proof, no skipped analysis or assumed
pragmas, fully analyzed SPARK entities, and discharged flow/proof obligations. Every expected unit needs its own
report, and the aggregate obligation count must be positive. Empty reports, zero obligations, incomplete analysis,
unproved checks, and unknown completion/proof states fail. The supported JSON shape is the installed FSF GNATprove
15 toolchain's per-unit report; future incompatible formats require an adapter update. A successful invocation
without conforming proof evidence returns a compatibility error, including when its cached result is replayed.

At this stage the qualification operation domain and cached local-check contract were version 2. Earlier evidence must be
requalified. Cached checks must match the candidate, source, configuration, proof applicability, and coverage input.
That stage changed no approval requirement or exported release-evidence schema. The fourth-review changes below
subsequently replace descriptive remediation reference strings with independently resolved provenance.

### Local validation of N-01–N-06 on 2 December 2026

- `alr exec -- gnatls --version`: GNATLS 15.2.0 from the selected `gnat_native=15.2.1` package.
- `QUALITY_MANAGER_WARNINGS_AS_ERRORS=true alr build --validation -- -f`: passed.
- `QUALITY_MANAGER_COVERAGE=true QUALITY_MANAGER_WARNINGS_AS_ERRORS=true alr test`: 27/27 AUnit cases passed.
- Fresh GCC 15.2.0 gcov JSON, after removing prior counters: 8,365/9,285 executable production lines (90.09%).
  The inventory includes `main` and production package/spec/subunit lines, deduplicated by source path and line;
  dependency, test, and generated binder code are outside production scope. Defensive paths remain included.
- `alr exec -- gnatprove -P quality_manager.gpr --mode=prove --level=2 --checks-as-errors=on --warnings=error
  --report=all -u quality_manager-journal.adb`: passed. A temporary Ada driver also confirmed that the new validator
  accepts the actual per-unit Journal report from this toolchain, rather than only fixture JSON.
- `alr exec -- gnatdoc -P quality_manager.gpr` and `git diff --check`: passed.

The test runner accepts an optional AUnit name prefix, for example `./bin/quality_manager_tests 'release'` from
`tests/`. Normal `alr test` still runs the entire suite. Generated coverage, documentation, and temporary driver
artifacts are not part of this source change; `coverage/gcov-summary.txt` remains the historical stabilization record.
No live model-backed end-to-end release qualification was rerun for that stage. The full crash-after-native-completion
case remains additional integration work. The fourth-review changes below implement resolved remediation references.

## Fourth review — N-07 through N-10

These corrections extend the N-01–N-06 changes above. They were subsequently published in commit `596510c4`.

### N-07 — Candidate generations and qualification attempts

The immutable candidate identity is separate from its bounded qualification-attempt sequence. The operation identity
domain is version 3 and length-frames the release ID, candidate generation, phase, and positive attempt number.
Each attempt has an append-only authorization record bound to the complete candidate identity, and a separate durable
outcome. Normal qualification and recovery adopt the existing attempt and its phase journals. They do not silently
advance to another attempt after failure or an interruption.
Evidence envelopes and chunks also include the attempt number, so partially persisted output from a failed attempt
cannot collide with a successful retry. A current qualified-attempt projection selects the exported bundle while
the previous output remains immutable. Repeating candidate creation preserves its existing generation and status.

`release-retry ID TOKEN`, with `dry_run = false`, records an explicit operator authorization for a new attempt after
a failed terminal outcome. Repeating the token selects its existing attempt; an active attempt must be reconciled
first. There are at most sixteen attempts per generation, and qualified candidates cannot be retried. Tokens do not
authorize Improve publication, native model execution, or integration. The coordinator lease still fences configured
qualification and retry commands. Failed check records, journals, and earlier measurements remain intact.
The CLI `--dry-run` flag explicitly selects release preflight even when configuration enables real qualification;
unsupported combinations such as `release-retry --dry-run` are rejected before execution.

### N-08 — Assessment measurement origins

Both assessments must match the candidate project, source, policy, and toolchain. Release coverage and proof
applicability come from the final assessment. The bundle separately records the initial assessment ID and the coverage
and proof-applicability inputs used for local checks. If proof becomes applicable only after local checks, qualification
rejects the evidence as stale rather than claim that proof ran. Release evidence schema version 2 defines these fields
and the qualification-attempt number. Version 1 bundles require requalification.
An assessment ID cannot name contradictory local and final measurements. The exported `assessment_id` names final
coverage and proof applicability; `initial_assessment_id` names the separately retained local-check input values.

### N-09 — Resolved remediation history

Creation and generation changes persist immutable candidate source snapshots. Each generation after the first needs
a verified remediation edge from its preceding snapshot. The resolver binds actual work IDs, exact dispatch/task
mappings, approval content and policy fingerprints, native attempt identities, committed publication/execution/
integration/assessment/verification journals, and successful independent verification with zero regressions. Native
execution history includes earlier attempts as well as the candidate-producing attempt.

Reference records contain actual durable entity keys, record kinds, and SHA-256 integrity digests over length-framed
logical record content. The bundle exports the resolved candidate lineage and these real references. Cached success
and export re-resolve every reference and compare its content digest; missing approvals or altered verification records
are integrity errors, not apparently complete audit categories. Lineage collection is capped at 128 generations and
2,048 references. An older generation without enough historical evidence remains blocked.

### N-10 — Bounded inventories

The release inventory has an optional `limits` object, with bounded defaults even when it is omitted. Defaults are
64 path components, 100,000 inventory entries (directories included), 8 MiB accumulated relative-path bytes, 16 MiB
canonical manifest accounting, and 1 GiB total streamed file bytes per inventory pass. The schema declares hard upper
bounds; depth cannot exceed 256. Duplicate declaration checks use ordered sets.

Source traversal, optional source-copy preparation, and explicit artifact hashing enforce the same policy budgets
before accumulating more entries or hashing more bytes. Exceeding a budget clears the partial digest and returns
`Resource_Limit` / `qm.release.inventory-limit`. Local qualification stops further build/test/proof collection, cleans
owned workspaces, records a failed outcome, and cannot report reproducibility success. Tests cover every budget and
qualification with a committed inventory whose file-count budget is too small.

These changes do not constitute a new unattended-production qualification. The live model-backed, multi-generation
and crash-after-native-completion scenarios still require independent integration evidence.

### Local validation of N-01–N-10 on 2 December 2026

- `QUALITY_MANAGER_COVERAGE=true QUALITY_MANAGER_WARNINGS_AS_ERRORS=true alr test`: 27/27 AUnit cases passed,
  with no failed assertions or unexpected errors. The existing release cases now include environmental failure and
  explicit retry, preserved partial evidence, recovery after completed qualification phases, multiple native execution
  attempts, consecutive remediation cycles, measurement origins, corrupt provenance, and inventory exhaustion.
- After removing previous counters, matching gcov JSON reports 8,901/9,880 executable production lines (90.09%).
  The scope includes `main` and production package/spec/subunit lines, deduplicated by source path and line;
  dependency, test, and generated binder code are outside production scope. Defensive paths remain included.
- `QUALITY_MANAGER_WARNINGS_AS_ERRORS=true alr build --validation -- -f`: passed.
- `alr exec -- gnatprove -P quality_manager.gpr --mode=prove --level=2 --checks-as-errors=on --warnings=error
  --report=all -u quality_manager-journal.adb`: passed.
- `alr exec -- gnatdoc -P quality_manager.gpr`: passed.
- `alr exec -- gprbuild -P tools/quality_manager_tools.gpr` and `tools/bin/check_all`: passed. This static checklist
  reads the historical checked-in coverage summary; it does not certify fresh source coverage or a live release.
- JSON parsing of the new schemas and inventory files, and `git diff --check`: passed.

The selected package remains `gnat_native=15.2.1`, whose GNATLS and gcov report 15.2.0. Generated validation artifacts
remain outside this source change. The historical `coverage/gcov-summary.txt` was not replaced. These results validate
the local implementation and fixtures. At that validation checkpoint no new commit, push, or live model-backed
release qualification had been performed; the changes were subsequently published in `596510c4`.

## Targeted correctness review of 596510c4

### Coordinator lease lifetime and fencing

Configured qualification now attaches an Ada heartbeat task to the entire `Qualify_With_Remediation` scope,
including both assessments, both builds, tests, proof, candidate observation, and maintenance remediation.
Renewal extends the current ownership epoch without changing its fencing generation. It validates the owner,
generation, and expiration in a transaction and never reacquires an expired lease. A protected GNAT semaphore
serializes access to each database handle, including heartbeat reads and foreground transactions, and releases
through controlled finalization on early returns and exceptions. It holds no lock across external work.
Expiration is checked again
after obtaining the database write lock, so waiting for storage cannot revive expired ownership.

The existing process adapter has a task-local fencing check. Synchronous calls through Ada Quality, Improve,
model_runner, and the local command adapter validate the durable lease before launch and while waiting.
A failed renewal or validation is sticky for that scope. Running process groups are cancelled and reaped;
subsequent commands cannot launch. Qualification checkpoints also check ownership before finalizing evidence.
Interrupted assessments and native operations retain their existing journals for adoption or explicit intervention;
the stale process cannot issue new operations to resolve them. Cleanup joins the heartbeat before closing storage
and restores the previous task-local check on both normal and exceptional exits.

### Journaled candidate observation

Candidate observation uses `Verification.Establish_Assessment` instead of directly invoking Ada Quality.
A durable descriptor binds the pending observation to the candidate digest, observed Git commit, qualification
attempt, and remediation cycle. Its assessment operation length-frames the release ID, generation, attempt,
and stored cycle. The commit is rechecked after assessment before advancing the candidate generation.
Recovery skips an already completed maintenance cycle and preserves the stored cycle identity, even when the
invocation's local cycle counter restarts. A known assessment run is read and adopted. An interrupted invocation
without a durable run enters `Needs_Intervention`; it cannot silently execute another assessment.

### Complete workspace inventories

Source manifests now enumerate each root independently and compare complete source-input inventories.
Every original file remains covered, including authored files under build directories. Newly added Ada, GPR,
and C/C++ inputs are included even under `obj/` and `alire/`; an added input is exempt from source comparison
only when explicitly declared as a required `generated_source` artifact. Those artifacts are hashed in each
independent build. Exact declared non-source outputs and proof reports may be added. Other non-source files
under `obj/` and `alire/` are exempt only for known object, binder-index, and diagnostic suffixes;
unknown suffixes, scripts, and configuration remain covered. Undeclared additions elsewhere affect the digest.
All directory entries still consume the inventory budgets and symbolic links remain rejected.

Local-check contract version 3 and qualification operation/attempt contract version 4 prevent old evidence
from bypassing these checks. Earlier attempt records require a release with a new configuration identity.
The exported evidence schema remains version 2. This patch changes neither Improve approval requirements
nor the independent verifier's authority.

### Local validation of the targeted corrections on 2 December 2026

- `QUALITY_MANAGER_COVERAGE=true QUALITY_MANAGER_WARNINGS_AS_ERRORS=true alr test`: 27/27 AUnit cases passed,
  with no failed assertions, unexpected errors, or profiling errors. Existing suites cover the three regressions.
- The lease fixture runs four-second build commands under a two-second lease. A competing Ada task cannot acquire
  the active lease; deliberately replacing its fencing generation cancels the first build, prevents the second,
  and preserves the active qualification attempt without a terminal outcome. Boundary cases reject expired,
  missing, malformed, and stale lease renewals. Storage access uses GNAT's protected semaphore throughout.
- Durable checkpoint fixtures reconstruct observation before candidate-generation persistence, with either a
  committed assessment run or an ambiguous invocation. Replay adopts the known run without a new check, or
  records `Needs_Intervention`. These are persisted-state failure injections, not live coordinator termination.
- A successful build adding an undeclared Ada unit fails source integrity. Declaring that unit as a generated
  source permits it and compares its artifact. Independent inventory cases also detect added Ada units and scripts
  under `obj/`, and deletion of original source, while permitting known compiler intermediates.
- Fresh matching gcov JSON after deleting previous production/test counters: 9,079/10,078 executable production
  lines (90.09%). Scope includes `main` and production package/spec/subunit lines, deduplicated by source path and
  line. Dependency, test, and generated binder code are outside production scope; defensive paths remain included.
- `QUALITY_MANAGER_WARNINGS_AS_ERRORS=true alr build --validation -- -f`: passed.
- `alr exec -- gnatprove -P quality_manager.gpr --mode=prove --level=2 --checks-as-errors=on --warnings=error
  --report=all -u quality_manager-journal.adb`: passed.
- `alr exec -- gnatdoc -P quality_manager.gpr`: passed with the supported semaphore implementation.
- `tools/bin/check_all` and `git diff --check`: passed. The static checklist still reads the historical checked-in
  coverage record; the fresh measurement is recorded above. Generated validation artifacts remain untracked.

No live model-backed end-to-end release qualification was rerun. These local corrections do not certify unattended
production release readiness. They remain working-tree changes on top of `596510c4` at this validation checkpoint.
