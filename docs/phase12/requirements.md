# Phase 12 normative requirements

The operator programme supplied on 3 December 2026 is the source specification. These stable requirement identifiers
index its normative obligations; task-specific criteria remain in [task-catalog.json](task-catalog.json). A shorter
index does not remove any task criterion, safety gate, migration rule or final definition of done.

### REQ-P12-BASELINE

Freeze and verify exact component revisions, executable provenance, storage schemas and supported contracts before dependent implementation.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.

### REQ-P12-NATIVE

Use supported native requirement/task/dependency/verification APIs; preserve existing workflow state and never synthesize private records.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.

### REQ-P12-OWNERSHIP

Preserve authoritative component ownership; reuse existing engines, registries, databases and inference implementation.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.

### REQ-P12-ASSESSMENT

Assessments use immutable caller identities and canonical digests, atomic run allocation, fenced publication and exact recovery.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.

### REQ-P12-CANDIDATE

Candidate export is immutable, isolated, fresh and separately assessed; registered-source reporting remains authoritative.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.

### REQ-P12-PROTECTION

Protected policies, tests, coverage, interfaces, dependencies, permissions and quality infrastructure cannot be weakened without appropriate explicit authorization.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.

### REQ-P12-INTEGRATION

Independently qualify exact candidates before integration; preserve developer changes and allow rollback only with authorization and exact source.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.

### REQ-P12-DEPLOYMENT

Deployment and onboarding are inspected, planned, authorized, idempotent and recoverable; observe is the safe project default.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.

### REQ-P12-BACKUP

Coordinated backups capture all mandatory state under a valid quiescence contract; incomplete backups never become recovery points.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.

### REQ-P12-DEPENDENCIES

Use source-qualified dependency graph generations and bounded algorithms; mutable pins invalidate required consumers and downstream failures block integration.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.

### REQ-P12-NOTIFICATIONS

Notifications are durable, deduplicated and bounded; routine successes are periodic, acknowledgement is not remediation authorization.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.

### REQ-P12-RESOURCES

Authoritative resource estimates and atomic reservations constrain scheduling; unknown capacity defers, configured concurrency remains an upper bound.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.

### REQ-P12-HEALTH

Independent supervision and health transitions preserve assessment availability while preventing mutation on authoritative state integrity failures.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.

### REQ-P12-QUALIFICATION

Derive production qualification from genuine independent evidence under operator-approved thresholds; fixtures cannot satisfy operational tasks.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.

### REQ-P12-ADAPTATION

Only verified outcomes guide deterministic model/strategy choices; model_runner retains inference ownership and strategy changes cannot reset budgets.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.

### REQ-P12-MIGRATION

Migrations are atomic, restart-safe, identity-preserving and history-preserving; newer unsupported schemas fail closed.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.

### REQ-P12-CONTRACTS

Version external contracts; validate discriminator, identity, completeness and enums; commit producers before dependent consumers.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.

### REQ-P12-VALIDATION

Use Ada 2022, Alire, AUnit, GNATdoc, applicable GNATprove, 120-column sources, complete >=90% production coverage, and applicable release checks.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.

### REQ-P12-ACTIVATION

Require separate explicit operator authorization for production activation and sensitive changes; no implementation instruction constitutes activation approval.

Acceptance: Mandatory Phase 12 acceptance gates and the linked task-specific positive, negative, concurrency and recovery cases pass.


## Mandatory detail

Assessment operations expose Prepared, Running, Interrupted, Recovering, Completed, Failed and Cancelled states,
Registered_Source and Candidate_Source scopes, immutable operation/request identity, exact project/source/policy/
toolchain/dependency/profile/attempt binding, atomic run allocation, fenced ownership and immutable terminal results.
Legacy assessments preserve their identities and evidence. Legacy check remains supported.

Candidate descriptors bind execution operation, qualified project, native task/revision, workspace identity/generation,
baseline/candidate fingerprints, manifest digest, execution policy and changed files. Exports are immutable; builds
use separate writable staging. Candidate evidence does not replace registered-source status. Preliminary Improve
verification binds the exact plan/task contract and cannot close the authoritative task.

Coordinator candidate success must follow Awaiting_Candidate -> Candidate_Assessing -> Candidate_Verifying ->
Candidate_Qualified -> Awaiting_Integration -> Awaiting_Assessment -> Verifying -> Verified. Rejection precedes
integration when any candidate gate fails. Failed final verification enters Integration_Recovery. The existing
transition validator owns these transitions. Qualification is Native AND Freshness AND Scope AND Protection AND
Target AND Regression AND Impact, each with independently inspectable evidence. Unresolved downstream impact blocks
unattended integration until dependency qualification is implemented.

Protected resources include policies, coverage configuration, release checkers, public interfaces, dependency
manifests, test integrity, native permissions and quality infrastructure. Unknown semantic changes require review.
Integration authorization binds candidate digest, baseline, task revision, execution generation, verification,
policy, fence and expiry. Interactive workflows retain their existing policy unless explicitly governed.
Rollback requires authorization and exact integrated source; concurrent developer work prevents restoration.

Project modes are Disabled (no work), Observe (assessment/planning only), Supervised (authorized execution, manual
integration), and Autonomous (execution/integration limited by global and project policy). A project policy may
restrict but never enlarge global authority. Observation is onboarding's default.

Backups include Ada Quality/Improve/coordinator databases, native project workflows, required Git objects,
configuration, policies and candidate evidence. Snapshot quiescence, canonical manifests, checksums, atomic
publication, retention of the last validated recovery point and staged identity-checked restoration are mandatory.
Migrations are atomic, restart-safe, index/reference validated, historical/identity preserving, and reject newer
unsupported formats and incompatible writers.

Dependency inventory covers production, test, build and tooling dependencies by source-qualified identities.
Graph generations include mutable versus immutable edges, bounded closures, reverse impact, SCCs, deterministic
ordering and fingerprints. Isolated candidate overlays never modify registered manifests. Every mandatory consumer
must pass independently, with fenced scheduling preventing concurrent invalidation.

Notifications immediately surface critical security, authorization violations, unsafe integration, corruption,
exhausted attempts and operator decisions. Routine successes belong in daily/weekly summaries. Delivery is durable,
deduplicated and bounded; local inbox/journal requires no external transport. Optional transports need configured
authority. Acknowledgement never approves/remediates an issue. A failed model cannot prevent independent assessment;
authoritative state corruption prevents autonomous mutation. An independent supervisor detects coordinator failure.

Resources use authoritative host/model capabilities, conservative sampling, atomic leased reservations and durable
admission explanations. Unknown capacity defers. Scheduler concurrency is an upper bound; resource shortage can
reduce it. Inference settings, adaptive sampling and native execution remain owned by model_runner.

Telemetry counts only independently verified remediation, binds actual model/inference/execution, deduplicates replay,
and explains deterministic compatible/resource-bounded strategy selection. Strategy changes cannot reset attempts,
expand permissions or change acceptance. Stale portfolio observations are bounded advisory data.

Every external response validates schema, command discriminator, exact identity and completeness. Unknown enums,
unsupported versions and missing fields fail closed. Result classification is distinct from exit status. Invalid
requests/contracts/state and authorization violations never become automatic success; interruptions reconcile exact
identity, shortages defer, source/policy changes invalidate, rejected candidates use bounded alternatives, and exhausted
attempts escalate. Toolchain/evidence faults must be repaired or recovered, not counted as model strategy success.

## Final definition of done

All 94 tasks and every phase gate must have actual verification; exact compatible revisions, zero critical safety/
authorization defects, idempotent assessment recovery, pre-integration independent qualification, guarded integration
recovery, downstream qualification, deploy/onboard/backup/restore, notifications/admission/health, real production
qualification, evaluated adaptive outcomes, AUnit, >=90% coverage, applicable proof/docs/release checks, signed final
evidence and separate explicit activation authorization are all required. None is inferred from implementation,
compilation, old repository reports, an agent's success statement, or a proposed threshold.
