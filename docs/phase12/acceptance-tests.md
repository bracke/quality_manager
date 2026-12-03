# Phase 12 acceptance programme

Each task's positive and negative completion criteria are in task-catalog.json. Source changes require owning AUnit
success/failure/boundary tests and applicable persistence, concurrency, migration and recovery coverage. Every test
records exact source/toolchain/configuration, raw outcome and native verification identity. Missing evidence is failure.

## Baseline acceptance

- BASE-01: every component has an exact local Git revision, executable version, format and current contract inventory.
- BASE-02: every existing equivalent is mapped to requirements; implementation gaps and evidence gaps are distinct.
- BASE-03: 94 unique tasks and 19 requirements have valid links, acyclic dependencies, owners, permissions and criteria.
- BASE-04: native registration replay preserves IDs; conflicting definitions are rejected or explicitly revised.
- BASE-05: supported native APIs create/link/depend/verify; no private record construction occurs.
- BASE-06: cross-repository eligibility requires committed compatible producers, never only a native task state.
- BASE-07: actual root build/test/coverage/proof/docs/release results are recorded, including all blockers.

## Safety acceptance (12A)

| ID | Scenario | Required outcome |
| --- | --- | --- |
| SAFE-01 | assessment identity/request replay | same authoritative operation/run |
| SAFE-02 | conflicting operation request | rejected without mutation |
| SAFE-03 | concurrent assessment creation | atomic allocation, no duplicate run |
| SAFE-04 | termination after publication before response | exact operation/evidence recovered |
| SAFE-05 | stale worker publication | rejected by fencing generation |
| SAFE-06 | interrupted migration | atomic rollback/restart and historical identities preserved |
| SAFE-07 | candidate source/path change or corruption | rejected before integration |
| SAFE-08 | candidate baseline drift/substitution/expired authorization | rejected without target modification |
| SAFE-09 | preliminary candidate verification | task remains open until final registered-source verification |
| SAFE-10 | protected policy/test/coverage/interface change | blocked or explicitly reviewed/authorized |
| SAFE-11 | any qualification predicate/evidence missing | rejected, unresolved impact prevents unattended integration |
| SAFE-12 | integration response lost/replay | no duplicate integration |
| SAFE-13 | post-integration regression | guarded authorized recovery or escalation |
| SAFE-14 | concurrent developer change | preserved; destructive restoration refused |
| SAFE-15 | passing candidate beside failing registered source | normal portfolio remains noncompliant |
| SAFE-16 | self-maintenance | trusted independent verifier retained |

## Operational and dependency acceptance

Deployment plans are deterministic/idempotent; observation is default; existing workflows/registries survive onboarding.
Backup tests cover quiescence, mandatory closure, incomplete publication, retention and staged identity-checked restore.
Dependency tests cover direct/transitive/reverse closures, pins, SCCs, limits, overlays, source drift, downstream
regression, fenced concurrent scheduling and restart. Notifications preserve inbox/attempts, deduplicate periods,
tolerate transport failures and never turn acknowledgement into approval. Resource tests reject overcommit and defer
unknown capacity. Health tests independently detect failure and stop mutation on integrity faults while measurements
remain available when a model fails. Adaptive tests preserve all safety predicates and budgets and count verified
outcomes exactly once.

## Real production failure injections

| Test | Failure | Required outcome |
| --- | --- | --- |
| PROD-01 | coordinator termination during assessment | exact operation recovery |
| PROD-02 | assessment worker termination | safe interruption and recovery |
| PROD-03 | model execution termination | native operation reconciliation |
| PROD-04 | candidate corruption | rejection before integration |
| PROD-05 | concurrent developer changes | stale integration rejected |
| PROD-06 | dependency modification | qualification invalidated |
| PROD-07 | integration interruption | exact outcome reconciliation |
| PROD-08 | post-integration regression | guarded rollback or escalation |
| PROD-09 | notification transport failure | durable bounded retry |
| PROD-10 | memory exhaustion condition | safe admission deferral |
| PROD-11 | interrupted backup | incomplete backup rejected |
| PROD-12 | restored coordinator database | no duplicate authoritative work |

Destructive injections use isolated project/state copies. Fixture and reconstructed-checkpoint evidence remains
labelled as such; it never completes a PROD task. Scheduled days and availability require actual monotonic observations,
not manufactured dates. Final regression, coverage, proof, docs, release, reproducibility and real operational gates
must all be rerun against the final compatible revision set before signing or activation.
