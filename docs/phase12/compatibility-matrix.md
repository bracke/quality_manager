# Phase 12 compatibility matrix

The exact five source revisions are in baseline.md. This matrix records compatibility evidence, not merely names
that resemble proposed contracts. A dirty worktree or successful version probe is not a released contract.

| Producer | Current consumer compatibility | Proposed Phase 12 additions | Gate |
| --- | --- | --- | --- |
| AQ 7f33114fa88f7070176d912d85239744ad5b5f59 | schema 8, durable assessment operation, immutable candidate assessment and reporting | dependencies and snapshots | assessment/candidate/reporting owner contracts qualified; complete candidate runtime orchestration remains A14 |
| IMP 4db56761ed76139368bb8f9857a24ec585d0f387 | exact plan/content/revision, JSON v2, storage 8, distinct preliminary candidate API | read-only exact candidate verification; snapshots remain pending | candidate API qualified against AQ 7f33114 and MR efe5dd86; native programme receipt and pin-free publication remain pending |
| MR 7426951bb415483a68e9d097dd1ae78a69832ec1 | native Framework/headless work-v1, immutable native-candidate-v1 export, qualified-integration-v1 and separately authorized qualified-recovery-v1 | resources, telemetry and snapshots | A06/A13/A15 native owner contracts qualified; actual A14/A15 coordinator bridges pass; native programme receipts, A16 real-model safety and P12-A16-NUM-001 resolution remain pending |
| AQS d7cc6e7f7f8dcdb88bfe14308cbbde50c8c328ec | source-qualified Reporting/read-only JSON with candidate isolation | later dependency and operational reporting | A08 reporting contract qualified against AQ 7f33114; native programme receipt remains pending |
| QM A14 at 196f2adc726335093c2c92bad5164dff61a4b69c; A15 in its linked owner receipt | schema 3, fenced candidate lifecycle, protected decisions, complete qualification, independent integration and separate recovery authority | deployment, dependency and production operations | A10–A15 owner validation passed; [recovery receipt](qualified-recovery-qualification.md) binds the current source and evidence; schemas 1/2 require explicit writable migration; native programme receipts and A16 remain pending |

## Verification receipt for each new producer contract

Each future row must name contract ID/version, owner repository, clean committed revision, migration range,
positive/negative/replay/concurrency tests, native verification ID and evidence digest, and the consuming revision.
Until those fields exist and resolve, dependent mutation is unavailable. Existing public APIs remain supported or
receive an explicit versioned extension; no caller may construct private records.

The programme's proposed package/CLI names are not advertised as available merely because they occur in this
documentation. The operator approved the separate production-qualification thresholds on 5 December 2026; that
contract decision neither implements producer additions nor supplies the required operational evidence.

## Validated baseline compatibility repair

AQ `444db18801f22ac7f36df6340e16eb6fd7cb3a29` adds the pure `Assessment_Operations` domain API without changing schema 6
or the existing CLI. Strict changed-unit compilation, 61/61 AUnit cases, exact 12,386/13,616 production line coverage
(90.96%), API documentation and the independent release check pass on its clean committed tree. The release log is
SHA-256 `b0b4db80fc8c93f6d3e3532e630b675f9c634c3d33f6110e4ea0b4736b354afc`.
Native producer verification and a consuming revision remain pending; this does not enable durable operation dispatch.

AQ feature branch `phase12-assessment-preparation-20261210` contains qualified preparation commit
`0ef5f1f7ebfbb6e1601c3bd73db827cbe454aa35`: schema 7 atomically adds operation tables while preserving schema-6 UUIDs
and historical rows. Strict compilation, 63/63 tests, 12,789/14,022 production lines (91.20%), full GNATdoc and the
unchanged independent release checker pass. Source fingerprint is `796bbb320a7f094a`; release-log SHA-256 is
`86a12de243f0b7b586d5d5dc9d33033f94bc000854af696c1b9ae084fa3e5de9`. Owner evidence is retained under
`ada_quality/obj/phase12-assessment-preparation-20261210/observations.json`. This preparation-only qualification preceded
main integration and 75/75 Summary compatibility; its native receipt remains pending. Execution is supplied by the
successor contract below, rather than inferred from the preparation result.

AQ `33803a1bf452269d6de8f8572a7e57bd4ec656ad` is now integrated on main. It adds registered-source execution and
reconciliation over the existing assessor, fenced producer-clock leases and atomic terminal publication. Schema 8
migrates prepared schema-7 operations without rebinding database, request or run identities. Its clean qualification
checkout passes strict builds, 64/64 tests, complete 13,586/14,854 production lines (91.46%) and the owner release
checker. Summary `acccaf10fc7d15d7db9af4abf4dad64dab7bbbbd` freshly passes strict compilation and 75/75 compatibility
tests against that exact producer source. New API documentation has no documentation warnings; existing unrelated
warnings and GNATdoc package-renaming diagnostics are retained. The owner source scan finds no SPARK declaration.
See [the qualification record](assessment-execution-qualification.md). This execution qualification precedes the CLI
contract below; the frozen five-producer baseline is unchanged.

AQ `71ac77c0114fe0947b30c2cc6615151ace643de6` is integrated on main with the strict six-action assessment operation
CLI and four shipped JSON schemas. Its clean qualification checkout passes strict builds, 66/66 tests, complete
13,915/15,194 production lines (91.58%) and the independent release checker. Summary at the same `acccaf10` revision
passes strict compilation and 75/75 tests against this exact producer. New API documentation has zero warnings;
existing unrelated warnings and GNATdoc diagnostics are retained. The owner source scan declares no SPARK.
See [the CLI qualification record](assessment-cli-qualification.md). Its consumer qualification follows below;
native programme receipts and candidate execution remain pending.

QM `3538cd97070abf42755911f6b266712dd2d12849` qualifies durable registered-source consumption of AQ `71ac77c`.
Its clean qualification checkout passes 28/28 AUnit groups and complete 9,886/10,968 production lines (90.13%),
warnings-as-errors validation, applicable Journal proof, GNATdoc, release checks and 5/5 native adapter acceptance
groups. Coordinator schema 2 requires an explicit writable upgrade from schema 1. The real producer CLI agrees with
the consumer request digest and retains run 1 after coordinator reopen and source drift. The fixture's incomplete
compliance remains explicit. See [the consumer qualification record](durable-assessment-consumer-qualification.md).
Native programme receipts and candidate integration remain pending.

MR `c88e092e8c8d895a27555f241ef24cf462f561b2` passes 1,222/1,222 owner tests and 35,122 repository checks.
Its strict instrumented native program completes a real Qwen3.5-4B coding trial: independent checks reject an
overflowing first edit, the model repairs it, and the separate hidden grader passes the result. The public inspector
resolves TASK-001 as complete with execution generation 1. Exact binaries, source hashes and grader artifacts are
retained under `model_runner/artifacts/inkling2/obj/phase12-c88e092e-20261210/`. The complete current-source coverage audit
passes at 151,780/168,594 lines (90.03%); its report and corrected counters are in `current-coverage/` there. Native
programme verification remains pending; this temporary-project trial does not qualify candidate integration or activation.

MR `ccc358044282e8c23a2d79e50eee65d310d692b3` requests the existing reasoning-output filter for model-backed work,
so `</think>status: done` reaches the strict report parser as a final claim. The operator's Qwen4-35B-A3B default,
with normal sampling and thinking settings, completes fresh headless work in 154 seconds through native independent
verification. A separate boundary grader passes, protected sources stay unchanged, and identical operation replay
returns the retained outcome without advancing generation 1. The validation build and 30/30 native workflow command
cases pass. Evidence is in `model_runner/artifacts/inkling2/obj/phase12-ccc35804-20261210/qwen4-headless/`.
The preceding full-suite and coverage receipts apply to `c88e092e`; full qualification of this repair remains pending.

AQS `acccaf10fc7d15d7db9af4abf4dad64dab7bbbbd` migrates its test fixtures from removed AQ root Storage calls to
`Storage.Registry` and `Storage.Assessments`, consuming AQ `d7d9cfb272838e34b6c1e6923ca593281cd72378`. Production reporting
and schemas are unchanged. The owner suite passes 75/75, changed units compile with -gnatwe, production coverage is
3,347/3,464 (96.62%), and the existing proof, documentation, staged release and aggregate release checks pass.
This supplements the immutable starting baseline; it does not advertise any proposed candidate-assessment contract.

IMP `b4bbf233723e469815274c79806bfbe9a35400ee` corrects its test action to invoke the same tools builder through
`alr exec --`. Source, public APIs and schemas are unchanged. The builder succeeds and the unchanged Phase 9 gate runs;
at that point its required shell-completion test was blocked by the interpreter installation, so that result was not
a release pass.

The subsequent IMP repair is committed in `7305e50e9a05af62947e6d4487f7ee8b569fd6ee`. Its strict suite passes 135/135
using genuine Fish 3.7.0 and Zsh 5.9 with zpty. The complete unchanged Phase 9 gate passes, including all five optional
runtime checks, exact 8,794/9,630 production line coverage (91.31%), SPARK proof and a diagnostic-free GNATdoc audit.
Optional-runtime fixtures consume the committed AQ Registry/Assessments APIs. The inference integration consumes
MR `401ec31d617dcf1a0b057c454cdbbbc14e327c75`, whose positive inference project closure is committed; this does not
qualify the later runner working-tree repairs or its still-open aggregate release gate. Improve's persistent schema
8 and JSON envelope 2 remain unchanged.

A separate bounded real-model Improve run reaches `Proposal_Ready` through direct constrained inference with the
Qwen model digest `37ae482d336108d23516fa35e8e0c4126688d81018b87178a18d752a1357814f`. Its CLI run persists one valid plan
through the documented deterministic refinement fallback and refuses a wrong model digest without creating state.
That CLI result does not claim acceptance of model refinement. Exact inputs, binaries and the full result are retained
in [implementation-status.md](implementation-status.md).
