# Coordinator recovery qualification

TASK-12A-15 coordinator owner validation passed against Model Runner
`7426951bb415483a68e9d097dd1ae78a69832ec1`. This receipt qualifies the separately authorized recovery
implementation. Native programme receipts, A16 real-model safety and the later Phase 12 production gates remain
separate work. The design and supported interfaces are in [qualified-recovery.md](qualified-recovery.md).

Observed current checks:

| Check | Result |
| --- | --- |
| Strict normal coordinator/test build | Pass with warnings as errors |
| Complete current normal AUnit suite | 34/34 groups, zero failed assertions or unexpected errors |
| Request, context, outcome and SDK evidence codecs | Passing original integration golden, independent recovery golden, byte bounds, substitution, duplicate/extension and clear-out cases |
| Independent recovery authority | Passing actual database predicates, separate grant, policy, fence, revocation and unchanged deadline cases |
| Actual authority CLI and file bounds | Passing separate process/database handoff and 524,288-byte limit |
| Journaled recovery components | Passing restoration, lost response, abort, intervention, immutable receipts and maintenance replay |
| Public native SDK/CLI/coordinator interoperability | Passing actual workspace integration, retained originals, exact-source restoration and replay beside a native writer |
| Complete instrumented coverage | 13,287/14,688 lines (90.46%); all 172 sources, 47 required production objects and 64 compiled notes |
| Production SDK helper coverage | 43/44 lines, included in the complete population |
| Atomic instrumented AUnit suite | 34/34 groups, zero failed assertions or unexpected errors |
| Applicable journal GNATprove | Three termination checks discharged, zero unproved checks; no new SPARK units |
| Warnings-enabled public GNATdoc | Exact original 122-warning baseline after line-number normalization; zero new API warnings |
| Source audit | Original maximum complexity 50, 15 complexity findings, two oversized files, zero long lines and 30 broad handlers; no new findings |
| Independent coordinator release checklist | Pass using the fresh complete coverage envelope; historical tracked coverage restored afterward |
| Native programme adapter acceptance | 5/5 groups, zero failures or unexpected errors |

The real native bridge uses a content-pinned independent coordinator verifier and actual native workspace,
preimage, task, CLI and journal implementations. It restores the original baseline, keeps remediation failed,
retains an immutable result, revokes the consumed grant and preserves a later developer edit on exact native
and coordinator replay. Its original agent invocation and independent upstream gate/failure witnesses are
explicitly simulated through supported public APIs. It is not a real-model remediation or production evidence.

An initial coverage command used the test directory and missed production counters; its result was rejected.
A subsequent complete audit rejected an inconsistent negative gcov count in concurrent qualification decoding.
The entire affected counter set was retained and excluded. Coverage compilation now uses atomic counter updates.
The fresh complete atomic suite and actual SDK helper acceptance parent passed before any counters were admitted.
No negative counters, failed-report data, partial test runs or threshold/population changes contribute to the
qualified result.

Audit-driven refactoring split recovery predicates and receipt reconciliation, and extracted the existing
append-only storage write routine into a separate body without changing its decisions. Registered-source
verification now preserves the distinct native and Ada Quality source domains. Repeated normal, instrumented
and real native interoperability checks passed after these changes.

The compiled validation snapshot has source fingerprint `bf5a4753fc9ce1f2`; its exact archive SHA-256 is
`9681e9ce052cd57db5e04ef80f909c9684bed4259831b6311b499cfc53d906f9`. This snapshot precedes the final
qualification-receipt and compatibility documentation updates. All production and test Ada bytes remain exact;
the complete coverage audit is repeated against final metadata before the owner commit.

Evidence is retained in the owning repository's ignored `obj/phase12-qualified-recovery-a15-20261213/` directory,
including complete coverage, notes/counters and admission, proof/documentation/audits, source snapshots, actual
native interoperability sources and logs, and normal/instrumented executables. Rejected evidence remains separate.

The tracked historical coverage summary is not current qualification evidence. No fabricated native records,
production activation or repository push are included. The producer's pre-existing `P12-A16-NUM-001` numerical
finding remains open for A16, as do the required real-model and later production qualification windows.
