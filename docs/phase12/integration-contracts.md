# Phase 12 integration contracts

Current producer interfaces are frozen by the baseline source revisions. Planned interfaces below are proposals,
not negotiated capabilities. No consumer may dispatch a proposed contract until its producer implementation,
strict schemas and acceptance evidence are committed and entered in compatibility-matrix.md.

## Existing supported surfaces

- Ada Quality: public Reporting/Storage/Checks/Execution APIs; project-list/check-plan/assessment/comparison JSON v1;
  database statistics v2 and persistent schema 6. Legacy check has no caller-owned durable operation identity.
- Improve: JSON envelope v2, exact revision/content authorization, exact-run planning/publication/verification,
  native task mapping and persistent schema 8. Registered-source final verification remains authoritative.
- Model Runner: Framework.Tasks/Intent/Stores/Configurations/Verification and Framework.Work; headless work v1,
  operation lookup, isolated workspaces, cancellation/recovery and controlled integration. Native task creation,
  requirement linking and dependency operations are public Ada APIs even where the headless CLI exposes only work.
- Summary: read-only Reporting API, source-qualified reports, JSON envelope v1; exit 0 means report rendered, not
  every project compliant. Candidate reporting isolation requires an explicit upstream scope extension.
- Quality Manager: schema-3 persistence with explicit schema-1/2 upgrade, exact identities, fenced candidate lifecycle,
  protected-resource decisions and complete candidate qualification; existing release qualification contract 4, local
  checks 3, release evidence 2, bounded process execution and policy intersection remain supported.

## Required versioned additions

| Contract | Producer | Consumer | Mandatory binding | Status |
| --- | --- | --- | --- | --- |
| assessment-operation-v1 | AQ | QM | operation/request digest, project, scope, source/policy/toolchain/dependency/profile/attempt, fenced state/run | owner CLI qualified and retained in AQ 7f33114, schema 8; durable registered-source consumption qualified in QM A05; complete candidate runtime adapter remains A14 |
| candidate-assessment-v1 | AQ | QM, IMP | registered project/policy, immutable candidate descriptor, source/manifest, candidate run scope | owner API qualified in AQ 2cb2c57 and retained in 7f33114; genuine candidate measurement accepted; complete QM adapter remains A14 |
| native-candidate-v1 | MR | QM, AQ, IMP | execution/task/revision/workspace/generation/baseline/candidate/manifest/policy/changed files | owner export/read API and declared CLI qualified in MR efe5dd86; replaces the earlier proposed candidate-workspace-v1 name; frozen primary baseline alias is preserved |
| qualified-integration-v1 | QM / MR | MR / QM | exact qualified candidate, baseline, task/execution generation, verification, policy, fence/expiry | committed producer MR 116b7d2; A14 coordinator dispatch/authority passes real native interoperability and complete owner gates; native programme receipts remain pending; see qualified-coordinator-integration-qualification.md |
| candidate-verification-v1 | IMP | QM | originating plan revision/task acceptance and exact candidate assessment; no premature task closure | owner Ada API qualified in Improve 4db5676 with genuine exact candidate acceptance; complete QM runtime adapter remains A14 |
| protected-resource-v1 | QM | QM | complete independent inventories, exact candidate/task/policy and separate durable protected-action grants | A11 owner component qualified in 31c20bd; no integration capability or model-supplied inventory authority |
| candidate-qualification-v1 | QM | QM, MR | all seven independently bound witnesses, complete candidate, effective policy, coordinator fence and finite validity | A12 predicate/atomic receipt qualified in 5db197b; A13 native guard retained by MR 7426951; A14 consumes the complete receipt and separate live grants; A16 real-model whole-pipeline safety remains pending |
| qualified-recovery-v1 | MR, QM | QM, MR | complete original integration, retained originals, exact failed independent verification, separate operator approval, current policy and live recovery fence | [A15 recovery owner receipt](qualified-recovery-qualification.md); exact native SDK/CLI/authority/replay bridge passes; restoration preserves failed remediation |
| native-recovery-evidence-v1 | QM read-only SDK adapter | QM | complete original native request, original-file descriptor identity and current native configuration/issuer/verifier | Eight-member bounded read-only contract; no decoded metadata grants mutation authority |
| dependency-inventory-v1 | AQ | QM | resolved qualified source identities, production/test/build/tool kinds, mutable/immutable resolution | missing |
| state-snapshot-v1 | state owners | QM | quiescence/snapshot generation, identities, required closure and committed checksums | not established |
| resource-capabilities-v1 | MR / hostkit | QM | authoritative host/model capacity and unknown-state semantics | not established |
| execution-telemetry-v1 | MR | QM | actual model/inference/native attempt identities and measured costs | not established |
| production-qualification-v1 | QM | operator/tools | approved contract, final revisions, immutable independently resolvable evidence and derived decision | missing |

## Enforcement

`tools/bin/phase12_native verify-producer PROJECT COMMIT` runs the supported Model Runner aggregate release checker
through that producer's existing native verification API. It requires a clean, exact revision and an initialized
workflow whose policy already permits Alire. A dedicated profile is added to full verification without replacing
existing profiles or expanding source permissions. Successful output is a schema-1 `phase12-producer-verification`
reference to the actual native verification record; completed failing checks retain their native evidence.
It does not complete
programme implementation tasks or substitute for the separate exact-source coverage gate.
The reference envelope is defined in `schemas/phase12-producer-verification-v1.schema.json`; its record must be
resolved in the pinned producer's native store before it can establish eligibility.
`tools/bin/phase12_native resolve-producer PROJECT REFERENCE` performs that resolution. It rejects malformed or
extended envelopes, a different or dirty revision, missing or failed native records, stale applicability and
superseded release checks. It does not accept a caller-supplied success flag.
`prepare-producer PROJECT` preserves existing scope rules and configures complete log retention. It excludes only
the existing ignored scratch tree and three derived Alire files, after checking Git's ignore rules and index;
tracked inputs are refused. Verification requires a complete snapshot before invoking expensive checks. Producer
commands resolve Alire and retain the caller's SDK/tool directories while removing transient Codex wrapper paths.
Build the
adapter before warming the owner's validation builds; keep shared dependency builds idle during verification.
`probe-producer PROJECT COMMIT` runs the compiler-version check and the focused template-initialization regression
under a separate native profile. It emits no release reference. This catches missing SDK tools before a full run.
`inspect-producer PROJECT [PROFILE]` diagnoses native applicability and compares retained/current file fingerprints;
`producer-result PROJECT RESULT` exports an
integrity-checked retained result through the supported native API.

`check-coverage-format FILE SOURCE TOOLCHAIN` validates the supported `gcov-production-lines-v3` measurement
envelope against independently supplied identities. It refuses missing or duplicate fields, unknown inventories,
caller verdicts, malformed or inconsistent counts, incomplete per-file pairs and evidence below the unchanged
90-percent floor. Its output explicitly supplies no producer qualification. The independent verifier remains
responsible for resolving the expected identities and running the owner gates.

Canonical request encoding uses length-framed SHA-256 with an explicit domain/version; identity algorithm/domain
must be preserved, not inferred from digest length. Existing native/quality opaque source fingerprints are not
silently treated as SHA-256 manifest digests. Unsupported fields, enums, schemas and discriminator/identity mismatches
fail closed. Processes returning zero do not establish quality success.

Producer-owned migrations preserve historical identities/evidence and reject newer unsupported formats. Allocation
and operation creation are atomic. Transactions never span external work. Every external side effect has persisted
intent, exact lookup/reconciliation and fenced publication. Candidate outputs remain isolated from registered status.

For every cross-repository edge, record producer commit, schema/API version, conformance evidence and consumer
commit before making the consumer eligible. A completed native task in another project is advisory until this
contract/revision check succeeds. Production activation and sensitive authority remain separate operator decisions.
