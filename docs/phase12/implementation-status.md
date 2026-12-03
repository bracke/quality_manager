# Phase 12 implementation status

This record distinguishes implemented behaviour, verified acceptance, committed producer contracts and operational
evidence. The absence of a code gap never substitutes for the absence of production evidence.

| Task | State | Evidence / next action |
| --- | --- | --- |
| prerequisite review corrections | committed | 6134fed8a975c4d06b36f967de884eb44487320f; prior validation in source-review-remediation.md |
| TASK-1200-01 | complete | five exact revisions/version probes/schemas and eight programme documents committed in 530d1e2; TASK-001 completed through native gates on VER-000002 |
| TASK-1200-02 | complete | 545c31720088f2b156439bdb8ce094489a62006c; 94 programme tasks and 19 requirements; three acceptance cases pass; TASK-002 completed through native gates on VER-000003 |
| TASK-1200-03 | in progress | AQ 60/60, MR 1,099/1,099 and QM 27/27 tests pass; Summary/Improve baseline failures remain; remaining gates below |
| TASK-12A-01 through TASK-12G-12 | planned / prerequisite-gated | all 91 downstream tasks are defined in task-catalog.json; no production completion claimed |

## Structured blockers and decisions

| ID | Affected work | Evidence / reason | Required resolution | Authority |
| --- | --- | --- | --- | --- |
| P12-B001 | AQ baseline environment, resolved | initial root build/test cannot resolve seven GPR dependencies; existing CI sibling setup reproduced with tracked manifests restored; configured build and 60/60 tests pass | retain the CI setup and exact dependency identities in verification receipts | environment/dependency owner |
| P12-B002 | production threshold freeze / 12E | proposed 5 projects / 30 remediations / 7 scheduled days / 95% availability not yet approved | explicit operator contract-freeze decision | operator |
| P12-B003 | Phase 12A-dependent consumers | proposed producer contracts are not implemented/committed | complete producers in dependency order and verify compatibility receipts | owning repositories |
| P12-B004 | 12E and 12G activation | actual production evidence and explicit activation authorization absent | genuine independently verified operation and later activation decision | operator / independent verifier |
| P12-B005 | strict validation interpretation | Summary validation compilation emits existing dependency warnings | record effective flags; run strict warnings-as-errors verification and fix owner violations rather than suppress them | source owners |
| P12-B006 | Summary baseline, resolved | fixtures migrated to committed Registry/Assessments APIs in acccaf10fc7d15d7db9af4abf4dad64dab7bbbbd; 75/75 tests, strict changed-unit compilation, 96.62% coverage, proof/docs/full release gate pass | retain baseline failure and compatibility delta | AQS / AQ contract owners |
| P12-B007 | Improve test-action environment, resolved | b4bbf233723e469815274c79806bfbe9a35400ee runs the original builder/flags through alr exec; tools build and Phase 9 starts | retain separate environment/acceptance results | Improve packaging owner |
| P12-B008 | Improve strict shell-completion gate, operator decision pending | genuine temporary Fish/Zsh found through Alire; strict run passes 134/135, with IMP_ASSETS_SMOKE failing; Zsh zpty cannot load from its compiled system path and MODULE_PATH from the environment is ignored | approve genuine system interpreter installation or retain the blocker; do not skip the test | installation operator |
| P12-B009 | MR aggregate release gate | repository stage reports 53 failures, including CLI help mismatches, stale compilation evidence, unused public shader operations and stale measured figures | repair or rebuild in the owning repository and rerun full checks; do not treat 1,099 passing tests as a release pass | MR owner |
| P12-B010 | MR production line coverage | no current complete production-line measurement established by the existing suite/aggregate gate | establish exact-source complete coverage through the owning tooling before claiming the 90% gate | MR / measurement owner |
| P12-B011 | Improve public API documentation audit | the documented gnatdoc --generate public --warnings command exits zero but emits missing-entity/parameter/return documentation warnings; Phase 9 explicitly rejects warnings | repair owner documentation and rerun the unchanged audit; exit zero alone is insufficient | Improve owner |

## Observed baseline commands

All results below are actual local executions on 3 December. These are separate from historical coverage reports.

| Component | Forced validation build | Existing test action | Additional checks |
| --- | --- | --- | --- |
| QM | passed; explicit QUALITY_MANAGER_WARNINGS_AS_ERRORS=true rerun passed | 27/27 passed | fresh matching coverage 9,079/10,078 (90.09%); Journal proof and static release checker pass; GNATdoc exits zero with a package-renaming diagnostic |
| AQ | initial dependency failure; passed after documented CI setup | initial dependency failure; configured 60/60 passed | fresh exact coverage 12,125/13,369 (90.69%); GNATdoc exited zero with package-renaming diagnostics; release checker passes |
| IMP | passed | original builder-path failure repaired; strict Phase 9 run with temporary interpreters passes 134/135 | earlier optional-shell suite passes 135/135 and 8,794/9,630 (91.31%) coverage; SPARK proof passes; documentation audit emits warnings; full gate is blocked |
| MR | passed | 1,099/1,099 passed | full aggregate exits 1: repository stage 53 failures; numerical conformance 227,688 sequences, zero outside tolerance; fixture checks also report defects |
| AQS | passed with dependency warnings | initial compile failure; repaired fixtures pass 75/75 | strict changed units; 3,347/3,464 (96.62%) coverage; SPARK proof, GNATdoc, staged release and full checker pass |

The original failed commands and configured reruns remain distinct evidence. AQ's existing CI intentionally resolves
sibling development links into generated Alire state while restoring tracked manifests; no producer source was changed.
That configured run used local database revision 4583c554293743ce0b5b61c5d5fe4da4629ca70f and project_tools revision
d6779d2509ac6859ee15363328e868e5b62fb992; these differ from the older CI checkouts and must not be conflated with them.

The registration acceptance suite caught an incorrect native custom-field lookup before task completion. Its repair
rejected accidental candidate duplicates through public transitions, retaining history and the original TASK-001–094
bindings. No remediation/assessment/model execution was launched. A later fixture assertion was corrected to compare
exact bytes before/after rather than assuming Text_IO newline behaviour. Successful final acceptance evidence is
is retained in the final native receipts below.

Native receipts now record the baseline catalogue on VER-000002 and registration on VER-000003. Both passed their
actual catalogue and three-case AUnit profile and completed through native gates. TASK-003 is running for the baseline
audit. These receipts certify programme registration, not the 91 later tasks or the overall Phase 12.0 gate.

Fresh coordinator coverage discarded an invocation from the wrong working directory and a mixed-environment
compiler-note run. The accepted measurement rebuilt application and tests in the same tests-crate Alire environment,
reset all prior counters, passed 27/27 cases and CLI checks without profiling errors, and reconciled matching gcov
records by production source path and line. All 10,078 eligible lines remain included. Historical committed coverage
reports were preserved; generated measurements stay outside Git.

The full MR aggregate was allowed to finish: 227,688 conformance sequences produced zero values outside tolerance,
while repository and fixture quality checks failed. The checker exited 1. This is a failed full gate, despite its
passing numerical comparisons and AUnit suite.

Temporary shell packages were genuine distro Fish 3.7.0/Zsh 5.9, with original downloaded package checksums retained.
They were extracted under a private /tmp directory, not installed into the system. Zsh's documented security rule
ignores a startup MODULE_PATH from the environment; its unmodified -f completion test requires the zpty module at the
compiled installation path. A static distro Zsh also lacked that module. The strict 134/135 outcome remains a failure.
An installation simulation proposes only fish, fish-common, zsh and zsh-common, with no upgrades/removals. Operator
approval was requested before any system installation. Proposed production thresholds remain a separate pending decision.

## Commit and evidence discipline

Native task identifiers, actual command exits, evidence digests and committed revisions will be added as they are
observed. A task is complete only after its criteria, contracts and required verification pass and its source is
committed before dependent implementation. Native project-local dependency completion cannot waive a missing
cross-repository compatibility receipt. Pending threshold approval does not prevent independent baseline inspection.

Phase 12.0 gate: not yet passed. No later phase or production qualification/activation is complete.
