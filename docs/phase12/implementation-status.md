# Phase 12 implementation status

This record distinguishes implemented behaviour, verified acceptance, committed producer contracts and operational
evidence. The absence of a code gap never substitutes for the absence of production evidence.

| Task | State | Evidence / next action |
| --- | --- | --- |
| prerequisite review corrections | committed | 6134fed8a975c4d06b36f967de884eb44487320f; prior validation in source-review-remediation.md |
| TASK-1200-01 | complete | five exact revisions/version probes/schemas and eight programme documents committed in 530d1e2; TASK-001 completed through native gates on VER-000002 |
| TASK-1200-02 | verified; commit pending | 94 programme tasks and 19 requirements registered through public Framework APIs; all three registration acceptance cases pass; TASK-002 completed through native gates on VER-000003 |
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
| P12-B006 | Summary AUnit baseline, repair under validation | initial tests call removed AQ root Storage APIs; fixtures now use committed Registry/Assessments children; 75/75 tests and strict compilation of changed units pass | complete owner coverage/proof/docs/release gates and commit compatibility repair | AQS / AQ contract owners |
| P12-B007 | Improve exact test action | raw gprbuild action cannot locate its dependency GPR projects although alr build resolves them | invoke the existing builder through the declared Alire environment and rerun | Improve packaging owner |
| P12-B008 | Improve aggregate release gate | existing check_phase_9 refuses to start without Fish and Zsh; both are required completion-test interpreters | provide genuine interpreters, then rerun the unchanged gate; no substitutes or skipped checks | installation operator |
| P12-B009 | MR aggregate release gate | repository stage reports 53 failures, including CLI help mismatches, stale compilation evidence, unused public shader operations and stale measured figures | repair or rebuild in the owning repository and rerun full checks; do not treat 1,099 passing tests as a release pass | MR owner |

## Observed baseline commands

All results below are actual local executions on 3 December. These are separate from historical coverage reports.

| Component | Forced validation build | Existing test action | Additional checks |
| --- | --- | --- | --- |
| QM | passed; explicit QUALITY_MANAGER_WARNINGS_AS_ERRORS=true rerun passed | 27/27 passed | Journal GNATprove passed; GNATdoc exited zero and emitted a package-renaming diagnostic; documentation audit remains explicit |
| AQ | initial dependency failure; passed after documented CI setup | initial dependency failure; configured 60/60 passed | fresh exact coverage 12,125/13,369 (90.69%); GNATdoc exited zero with package-renaming diagnostics; remaining release audit pending |
| IMP | passed | initial action failed before tests: raw builder lacks Alire dependency environment | existing instrumented AUnit suite passes 135/135; production coverage 8,794/9,630 (91.31%); check_phase_9 blocked by missing Fish/Zsh |
| MR | passed | 1,099/1,099 passed | aggregate release checker build/run pending |
| AQS | passed with dependency warnings | initial compile failure; repaired fixtures pass 75/75 | both changed units pass forced -gnatwe compilation; coverage/proof/docs/release pending |

The original failed commands and configured reruns remain distinct evidence. AQ's existing CI intentionally resolves
sibling development links into generated Alire state while restoring tracked manifests; no producer source was changed.
That configured run used local database revision 4583c554293743ce0b5b61c5d5fe4da4629ca70f and project_tools revision
d6779d2509ac6859ee15363328e868e5b62fb992; these differ from the older CI checkouts and must not be conflated with them.

The registration acceptance suite caught an incorrect native custom-field lookup before task completion. Its repair
rejected accidental candidate duplicates through public transitions, retaining history and the original TASK-001–094
bindings. No remediation/assessment/model execution was launched. A later fixture assertion was corrected to compare
exact bytes before/after rather than assuming Text_IO newline behaviour. Successful final acceptance evidence is
required before TASK-1200-02 can complete.

Native receipts now record the baseline catalogue on VER-000002 and registration on VER-000003. Both passed their
actual catalogue and three-case AUnit profile and completed through native gates. TASK-003 is running for the baseline
audit. These receipts certify programme registration, not the 91 later tasks or the overall Phase 12.0 gate.

## Commit and evidence discipline

Native task identifiers, actual command exits, evidence digests and committed revisions will be added as they are
observed. A task is complete only after its criteria, contracts and required verification pass and its source is
committed before dependent implementation. Native project-local dependency completion cannot waive a missing
cross-repository compatibility receipt. Pending threshold approval does not prevent independent baseline inspection.

Phase 12.0 gate: not yet passed. No later phase or production qualification/activation is complete.
