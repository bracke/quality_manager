# Phase 12 — Autonomous Production Qualification

Source: operator implementation programme supplied 3 December 2026. This programme extends the existing five
repositories; it creates no separate application or execution engine. The implementation baseline is recorded in
[baseline.md](baseline.md), the normative obligations in [requirements.md](requirements.md), and the executable
work catalogue in [task-catalog.json](task-catalog.json).

The source programme's section 25 says both 90 and 94 tasks. Its enumerated phase counts and actual catalogue
contain **94**: 3 + 16 + 13 + 9 + 17 + 12 + 12 + 12. The enumeration governs; no task has been omitted.

## Execution rules

1. Inspect prerequisites and existing implementation before modifying source. Retain equivalent existing behaviour.
2. Use supported Ada APIs first, otherwise declared versioned CLI/JSON contracts. Unknown contracts fail closed.
3. Register native requirements/tasks and record real verification. Never write private native storage records.
4. Commit a verified producer change in its owning repository before implementing dependent consumers.
5. A native project-local dependency is insufficient evidence of cross-repository completion. Require the exact
   committed producer revision and compatible, verified contract before dispatching a dependent implementation.
6. Use Ada 2022 and Ada-only new tooling, standard Alire layouts, separate AUnit crates, applicable proof/docs,
   complete >=90% production-line coverage, and 120-column Ada sources. Never weaken a quality or authority gate.
7. Preserve upstream ownership and existing engines, journals, registries, databases, and inference policy.
8. Record missing prerequisites as structured blockers and continue independent eligible work.
9. Fixtures never satisfy real production qualification. Activation requires its own explicit operator approval.

## Gates and order

| Phase | Gate |
| --- | --- |
| 12.0 | Exact baseline, native tasks, interfaces and actual existing validation results recorded |
| 12A | Independent candidate qualification cannot be bypassed by autonomous integration |
| 12B | Observation-mode installation, onboarding, complete backup and isolated restoration demonstrated |
| 12C | Every required affected consumer independently verified before shared-library integration |
| 12D | Bounded resource admission, independent health supervision and actionable exception reporting demonstrated |
| 12E | Approved thresholds and all safety/recovery gates backed by actual independently verified production evidence |
| 12F | Actual adaptive effectiveness/cost comparison without weaker safety or reset budgets |
| 12G | Final compatible revisions, all gates, signed evidence and explicit activation authorization |

12B and 12C may proceed concurrently after 12A. 12D follows the 12B gate. 12E follows 12A–12D; 12F follows 12E;
12G follows every preceding gate. Independent work may overlap only when source, object directories, evidence and
resource ownership do not conflict. Current upstream builds share mutable dependency object directories and run
serially. The catalogue adds the phase gate dependencies where the abbreviated task tables name only early tasks.

## Work items

Every catalogue item contains its identity, goal, owning repositories, normative requirements, existing entry files,
dependencies, permitted modifications, negative acceptance, verification profiles and evidence slots. Multi-owner
items require evidence from every owner. Operational items are explicitly marked. Native identifiers are mapped
back to these stable programme identifiers; an empty mapping is missing registration, not a completed task.

| Task | Owner | Goal | Dependencies |
| --- | --- | --- | --- |
| TASK-1200-01 | quality_manager | Freeze repository revisions | None |
| TASK-1200-02 | quality_manager | Establish native spec workflow | TASK-1200-01 |
| TASK-1200-03 | quality_manager, ada_quality, improve, model_runner, ada_quality_summary | Verify implementation baseline | TASK-1200-01 |
| TASK-12A-01 | ada_quality | Define assessment operation domain | TASK-1200-03 |
| TASK-12A-02 | ada_quality | Persist assessment operations atomically | TASK-12A-01 |
| TASK-12A-03 | ada_quality | Execute and reconcile assessment operations | TASK-12A-02 |
| TASK-12A-04 | ada_quality | Expose assessment operation CLI | TASK-12A-03 |
| TASK-12A-05 | quality_manager | Use durable assessment adapter | TASK-12A-04 |
| TASK-12A-06 | model_runner | Export immutable native candidates | TASK-1200-03 |
| TASK-12A-07 | ada_quality | Assess candidate source in isolated scope | TASK-12A-04, TASK-12A-06 |
| TASK-12A-08 | ada_quality, ada_quality_summary | Isolate candidate reporting | TASK-12A-07 |
| TASK-12A-09 | improve | Verify candidates against exact acceptance contracts | TASK-12A-07 |
| TASK-12A-10 | quality_manager | Persist candidate qualification lifecycle | TASK-12A-07, TASK-12A-09 |
| TASK-12A-11 | quality_manager | Enforce protected resource decisions | TASK-12A-10 |
| TASK-12A-12 | quality_manager | Evaluate complete candidate qualification predicate | TASK-12A-11 |
| TASK-12A-13 | model_runner | Enforce qualified integration authorization | TASK-12A-06, TASK-12A-12 |
| TASK-12A-14 | quality_manager | Dispatch independently qualified integration | TASK-12A-13 |
| TASK-12A-15 | quality_manager, model_runner | Recover failed post-integration verification | TASK-12A-14 |
| TASK-12A-16 | quality_manager, ada_quality, improve, model_runner, ada_quality_summary | Qualify safety integration | TASK-12A-01, TASK-12A-02, TASK-12A-03, TASK-12A-04, TASK-12A-05, TASK-12A-06, TASK-12A-07, TASK-12A-08, TASK-12A-09, TASK-12A-10, TASK-12A-11, TASK-12A-12, TASK-12A-13, TASK-12A-14, TASK-12A-15 |
| TASK-12B-01 | quality_manager | Define production configuration | TASK-12A-16 |
| TASK-12B-02 | quality_manager | Inspect deployment environment | TASK-12B-01 |
| TASK-12B-03 | quality_manager | Plan and apply authorized deployment | TASK-12B-02 |
| TASK-12B-04 | quality_manager | Verify service deployment and recovery | TASK-12B-03 |
| TASK-12B-05 | quality_manager, ada_quality | Discover eligible projects authoritatively | TASK-12B-01 |
| TASK-12B-06 | quality_manager, model_runner | Initialize missing native workflows safely | TASK-12B-05 |
| TASK-12B-07 | quality_manager | Persist project autonomy and onboarding history | TASK-12B-06 |
| TASK-12B-08 | quality_manager, ada_quality, improve, model_runner, ada_quality_summary | Freeze consistent state snapshot contracts | TASK-12A-16 |
| TASK-12B-09 | quality_manager | Collect coordinated backup inventory | TASK-12B-08 |
| TASK-12B-10 | quality_manager | Publish atomic verified backup manifests | TASK-12B-09 |
| TASK-12B-11 | quality_manager | Schedule backups and safe retention | TASK-12B-10 |
| TASK-12B-12 | quality_manager | Stage and verify restoration | TASK-12B-10 |
| TASK-12B-13 | quality_manager, ada_quality, improve, model_runner, ada_quality_summary | Qualify deployment and disaster recovery | TASK-12B-04, TASK-12B-07, TASK-12B-11, TASK-12B-12 |
| TASK-12C-01 | ada_quality | Expose authoritative dependency inventory | TASK-12A-16 |
| TASK-12C-02 | quality_manager | Persist portfolio dependency graphs | TASK-12C-01 |
| TASK-12C-03 | quality_manager | Implement bounded deterministic graph algorithms | TASK-12C-02 |
| TASK-12C-04 | quality_manager | Invalidate relevant dependency evidence | TASK-12C-03 |
| TASK-12C-05 | ada_quality, quality_manager | Create isolated candidate dependency overlays | TASK-12C-04 |
| TASK-12C-06 | quality_manager | Qualify mandatory downstream consumers | TASK-12C-05 |
| TASK-12C-07 | quality_manager | Schedule dependency-aware portfolio work | TASK-12C-06 |
| TASK-12C-08 | quality_manager | Report dependency state and impact | TASK-12C-07 |
| TASK-12C-09 | quality_manager, ada_quality, improve, model_runner, ada_quality_summary | Qualify dependency orchestration | TASK-12C-01, TASK-12C-02, TASK-12C-03, TASK-12C-04, TASK-12C-05, TASK-12C-06, TASK-12C-07, TASK-12C-08 |
| TASK-12D-01 | quality_manager | Define notifications and severity | TASK-12B-01, TASK-12B-13 |
| TASK-12D-02 | quality_manager | Persist notification inbox | TASK-12D-01 |
| TASK-12D-03 | quality_manager | Deduplicate and bound notification delivery | TASK-12D-02 |
| TASK-12D-04 | quality_manager | Deliver local notifications | TASK-12D-03 |
| TASK-12D-05 | quality_manager | Add optional notification transports | TASK-12D-04 |
| TASK-12D-06 | quality_manager | Generate periodic notification summaries | TASK-12D-02 |
| TASK-12D-07 | quality_manager | Expose actionable notification controls | TASK-12D-06 |
| TASK-12D-08 | quality_manager, model_runner | Expose authoritative resource capabilities | TASK-12B-01, TASK-12B-13 |
| TASK-12D-09 | quality_manager | Sample and estimate conservative capacity | TASK-12D-08 |
| TASK-12D-10 | quality_manager | Reserve resources atomically | TASK-12D-09 |
| TASK-12D-11 | quality_manager | Admit resource-bounded scheduled work | TASK-12D-10 |
| TASK-12D-12 | quality_manager | Recover resource deferrals and cancellations | TASK-12D-11 |
| TASK-12D-13 | quality_manager | Explain resource admission | TASK-12D-12 |
| TASK-12D-14 | quality_manager | Compute service health | TASK-12D-07, TASK-12D-13 |
| TASK-12D-15 | quality_manager | Detect supervisor failures independently | TASK-12D-14 |
| TASK-12D-16 | quality_manager | Integrate health with notification and admission | TASK-12D-15 |
| TASK-12D-17 | quality_manager | Qualify operational supervision | TASK-12D-01, TASK-12D-02, TASK-12D-03, TASK-12D-04, TASK-12D-05, TASK-12D-06, TASK-12D-07, TASK-12D-08, TASK-12D-09, TASK-12D-10, TASK-12D-11, TASK-12D-12, TASK-12D-13, TASK-12D-14, TASK-12D-15, TASK-12D-16 |
| TASK-12E-01 | quality_manager | Freeze production qualification contract | TASK-12A-16, TASK-12B-13, TASK-12C-09, TASK-12D-17 |
| TASK-12E-02 | quality_manager | Coordinate qualification using existing workflows | TASK-12E-01 |
| TASK-12E-03 | quality_manager | Persist immutable qualification stages | TASK-12E-02 |
| TASK-12E-04 | quality_manager | Evaluate authoritative qualification metrics | TASK-12E-03 |
| TASK-12E-05 | quality_manager | Export signed qualification evidence | TASK-12E-04 |
| TASK-12E-06 | quality_manager | Establish real production baselines | TASK-12E-05 |
| TASK-12E-07 | quality_manager | Perform supervised real-model remediation | TASK-12E-06 |
| TASK-12E-08 | quality_manager | Enable authorized low-risk autonomy | TASK-12E-07 |
| TASK-12E-09 | quality_manager | Demonstrate continuous multi-project operation | TASK-12E-08 |
| TASK-12E-10 | quality_manager | Qualify real recovery exercises | TASK-12E-09 |
| TASK-12E-11 | quality_manager, ada_quality, improve, model_runner, ada_quality_summary | Resolve defects found in production qualification | TASK-12E-10 |
| TASK-12E-12 | quality_manager | Decide production qualification from evidence | TASK-12E-11 |
| TASK-12F-01 | quality_manager | Persist verified remediation telemetry | TASK-12E-12 |
| TASK-12F-02 | quality_manager, model_runner | Bind exact execution and model identities | TASK-12F-01 |
| TASK-12F-03 | quality_manager | Aggregate replay-safe effectiveness and costs | TASK-12F-02 |
| TASK-12F-04 | quality_manager | Configure compatible model inventory | TASK-12F-03 |
| TASK-12F-05 | quality_manager, improve | Map objectives to permitted strategies | TASK-12F-04 |
| TASK-12F-06 | quality_manager | Rank strategies deterministically | TASK-12F-05 |
| TASK-12F-07 | quality_manager, model_runner | Execute persisted model and strategy selection | TASK-12F-06 |
| TASK-12F-08 | quality_manager | Select bounded adaptive retries | TASK-12F-07 |
| TASK-12F-09 | quality_manager | Maintain bounded portfolio observations | TASK-12F-08 |
| TASK-12F-10 | quality_manager | Report performance and strategy decisions | TASK-12F-09 |
| TASK-12F-11 | quality_manager, ada_quality, improve, model_runner, ada_quality_summary | Qualify adaptive strategies safely | TASK-12F-01, TASK-12F-02, TASK-12F-03, TASK-12F-04, TASK-12F-05, TASK-12F-06, TASK-12F-07, TASK-12F-08, TASK-12F-09, TASK-12F-10 |
| TASK-12F-12 | quality_manager | Compare adaptive production against qualified baseline | TASK-12F-11 |
| TASK-12G-01 | quality_manager, ada_quality, improve, model_runner, ada_quality_summary | Freeze final compatible revisions | TASK-12F-12 |
| TASK-12G-02 | quality_manager, ada_quality, improve, model_runner, ada_quality_summary | Run final AUnit and integration suites | TASK-12G-01 |
| TASK-12G-03 | quality_manager, ada_quality, improve, model_runner, ada_quality_summary | Measure final production-line coverage | TASK-12G-02 |
| TASK-12G-04 | quality_manager, ada_quality, improve, model_runner, ada_quality_summary | Prove applicable final SPARK units | TASK-12G-02 |
| TASK-12G-05 | quality_manager, ada_quality, improve, model_runner, ada_quality_summary | Validate final GNATdoc documentation | TASK-12G-02 |
| TASK-12G-06 | quality_manager, ada_quality, improve, model_runner, ada_quality_summary | Pass final authoritative release indicators | TASK-12G-03, TASK-12G-04, TASK-12G-05 |
| TASK-12G-07 | quality_manager, ada_quality, improve, model_runner, ada_quality_summary | Demonstrate clean reproducible builds | TASK-12G-06 |
| TASK-12G-08 | quality_manager | Repeat production qualification on final revisions | TASK-12G-07 |
| TASK-12G-09 | quality_manager, ada_quality, improve, model_runner, ada_quality_summary | Validate deployment and disaster recovery instructions | TASK-12G-08 |
| TASK-12G-10 | quality_manager | Export final signed compatibility and qualification evidence | TASK-12G-09 |
| TASK-12G-11 | quality_manager | Prepare production activation plan | TASK-12G-10 |
| TASK-12G-12 | quality_manager | Obtain explicit production activation authorization | TASK-12G-11 |

## Production configuration proposal

The proposed initial resource policy is enabled admission, 4,096 MiB minimum available memory, 10,240 MiB minimum
disk, 85% maximum CPU utilization, 10-second sampling, unknown capacity deferred, assessment estimate 2,048 MiB,
proof estimate 4,096 MiB, required model estimate for agents, and preferred interactive responsiveness. Proposed
scheduler upper bounds are two assessment workers, one agent, 3,600 seconds/task and two remediation attempts.
These are calibration proposals; they do not change the existing installation or grant autonomous authority.

Package/CLI extensions remain versioned engineering proposals until their producer contracts and acceptance tests
are committed. The separately approved qualification thresholds are recorded in
[production-qualification.md](production-qualification.md).
