# TASK-12B-08 native snapshot audit

The snapshot audit belongs to Quality Manager task `TASK-027`. Its sole
catalogue prerequisite is `TASK-12A-16` (`TASK-019`, generation 1,
`INV-000022`). Admission checks the completed native task, its invocation
and result, the retained safety history and the current safety audit bytes.

The protected reference is `docs/phase12/native-snapshot-proof.json`.
Its SHA-256 is fixed in `Phase12_Snapshot`. Changing any field requires
independent review and a new controller build. The reference identifies
the five qualified revisions and local evidence manifests. The checker
verifies the manifest contents, matches the four producer identities
against the coordinator receipt, and compares each owner's current
production sources and measured coverage with the qualified inventory.
The coverage floor applies separately to each owner. This qualification
uses the Linux x86-64 source selection and the local sibling repositories
under `/home/bent/Projekte/Ada`.

## Controller commands

Run the controller from the programme root. The following signatures
describe the commands. Only the two `check-` commands are document checks.

```text
phase12_native check-snapshot-owner PROOF SHA256
phase12_native check-snapshot-audit PROOF SHA256
phase12_native prepare-snapshot CATALOG PROJECT TEMPLATE PROOF MODEL
phase12_native verify-snapshot CATALOG PROJECT TEMPLATE
```

Preparation retains independent owner verification in native history
before granting the bounded audit its own profile. The model may read the
proof and audit and write only the audit. An existing audit blocks
preparation. The generic programme write denial remains in force.

The audit must include the exact binding line from the task, the source
fingerprint, and one row per owner containing the repository name, full
revision, manifest digest and covered/total line counts. A document check
alone cannot complete the task. Native verification requires the matching
current-generation work claim, captured file, agent, result and bounded
profile. All seven completion gates remain in force.

## Isolated admission test

Build `tools/phase12_native.gpr` and `tests/phase12_snapshot.gpr`.
The AUnit executable takes `--qualified-fixture PROJECT MODEL`, where
`PROJECT` is a disposable `positive/quality_manager` copy with the
unexecuted task. It expects a second disposable `negative/quality_manager`
copy alongside the positive tree. Each tree needs the catalogue entry
files of the five owners and the protected programme documents. The
positive copy also needs the qualified production inputs and the same
controller at `tools/bin/phase12_native`. The test reopens A16 in the
negative copy through the native task API. Never point it at live state.

The fixture provides no real-model execution, published backup, verified
restoration, activation authority or production credit.
