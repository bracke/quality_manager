# Qualified coordinator integration qualification

TASK-12A-14 implements qualified dispatch against the committed model_runner
`116b7d2352f50824ab1ce8c41ebf33bc41e1956d` contract. Its coordinator architecture,
authorization rules, compatibility effects and cancellation-monitor limitation are documented in
[qualified-coordinator-integration.md](qualified-coordinator-integration.md).
Native programme completion, A15 recovery, A16 real-model safety and production qualification remain separate gates.

| Owner check | Observed result |
| --- | --- |
| Forced strict instrumented build and final strict normal build | Pass with `QUALITY_MANAGER_WARNINGS_AS_ERRORS=true` |
| Final normal and freshly reset instrumented AUnit suites | 33/33 each, zero failed assertions or unexpected errors |
| Complete production coverage | 12,112/13,398 lines, 90.40%; 150 selected sources, 44 required production objects, 58 compiled notes |
| Applicable journal GNATprove | Three termination checks discharged, zero unproved checks |
| Warnings-enabled GNATdoc | Original 122-warning baseline retained exactly after line-number normalization; no new API warnings |
| Production source audit | Original maximum complexity 50, 15 complexity findings, two oversized files, zero long lines and 30 broad handlers |
| Independent coordinator release checklist | Pass using the fresh complete coverage envelope; historical tracked coverage restored afterward |
| Native public API interoperability | Real native record serialization, claim decoding and authorization decoding agree with the coordinator codec |
| Real native workspace/CLI/authority bridge | Actual sealed candidate applied once; unrelated source preserved; unavailable final verification explicit; replay preserves a later developer edit after expiry |
| Native programme adapter acceptance | 5/5 groups pass with the required sibling repositories present |

The native bridge uses a real native workspace engine and the normal A13 CLI, an independently frozen
coordinator verifier executable pinned by SHA-256, and the actual coordinator authority database/process handoff.
Its scripted model invocation and other upstream gate witnesses are explicitly simulated through public owner APIs.
It is interoperability evidence, not a real-model remediation, A16 safety qualification, production success or
disaster-recovery backup qualification. No private native records were fabricated.

Additional component cases cover complete context round trips and the 10,000-file bound, oversized and malformed
contexts, duplicate/unknown fields, all native binding substitutions, inconsistent native verification, exact CLI
option scoping, separate integration-grant revocation, lost execution fencing, corrupted retained evidence,
conflicting operation/context replays, protected authority namespaces and response loss without duplicate apply.
The streamed coordinator identity is checked against an independent SHA-256 implementation with explicit framing
across its internal buffer boundary. Quality and protection policy identities retain separate domains.

No database table/schema-version migration is required. New work optionally freezes `protection_policy_digest`;
legacy serialized work and qualification bindings remain compatible. Authorization events never inflate successful
verification counts. No production activation, repository push, notification or destructive recovery is included.

Evidence is retained under the owning repository's ignored
`obj/phase12-authorized-dispatch-a14-20261212/` directory, including normal executables, compiler notes and accepted
counters, complete per-source/per-line coverage, proof/documentation/source audits, actual native interoperability
sources and logs, and the exact source archive. Exploratory and failed runs remain separate from accepted counters.
The larger audit-process stack used for complete gcov JSON parsing is recorded in its reproduction instructions;
it changes no production code, coverage inventory, threshold or accepted test result.

This owner receipt does not waive the three real-system release workflow records or the later five-project,
30-remediation, seven-scheduled-day production interval and its availability threshold.
