# Native programme workflow

`phase12_native` is a development adapter in this crate, not an execution engine. It calls Model Runner's public
Framework configuration, intent, task, dependency, transition and verification APIs. It never writes private native
records. The baseline producer is `f88d6ffed848ca26234405ff7dec1c68757bbdda`; the main framework project is required
because its lightweight headless subcrate does not export configuration/templates/verification.

Build through the owning dependency environment, from `../model_runner`:

```text
alr exec -- gprbuild -P ../quality_manager/tools/phase12_native.gpr -j1
```

From the Quality Manager root:

```text
tools/bin/phase12_native check docs/phase12/task-catalog.json
tools/bin/phase12_native register docs/phase12/task-catalog.json . docs/phase12/native-workflow.template
```

Registration validates the bounded catalogue and dependency DAG before initializing state. It preserves unrelated
workflow state and authored files. Replays match native requirement provenance and task fields, preserve identifiers,
and reject conflicting objectives/authority/acceptance metadata. Requirement links may be extended through a native
task revision while it remains editable; they cannot be removed. The final native consistency check must be empty.

The 94 programme tasks are `TASK-001` through `TASK-094`, with the external Phase 12 identity retained as a native
custom field. Nineteen native requirements are linked to tasks. On 5 December 2026 the operator approved the production
qualification thresholds, so registration accepts that requirement with the distinct
`operator:phase12-thresholds` actor. Owner-project execution bindings, actual qualification evidence and committed
producer compatibility receipts are still required; central programme dependency links cannot establish
cross-repository implementation completion.

The portable state policy is applied by the native Git API. Its generated ignore policy excludes runtime locks,
workspaces and derived indexes. Portable definitions, append-only events and verification receipts are retained.
Do not edit native records or their generated ignore policy manually.

An initial adapter defect read custom fields without their native `field.` prefix. Acceptance replay detected duplicate
definitions. The explicit `repair-registration` command rejected the accidental candidate duplicates using public
transitions, preserving their audit history and the original 94 identities. It refuses to reject active or unrelated
tasks. This was programme registration; no agent, assessment or remediation execution was dispatched.

## Verification

The existing separate AUnit crate includes an explicit integration acceptance executable:

```text
alr -C tests exec -- gprbuild -P quality_manager_tests.gpr phase12_native_tests.adb -XQUALITY_MANAGER_WARNINGS_AS_ERRORS=true
tests/bin/phase12_native_tests
```

Run the executable from the repository root. Cases use owned disposable private workspaces and verify registration
replay, all 94 mappings, exact authored-file preservation, malformed/schema/duplicate/cycle/path rejection before state
creation, and rejection of conflicting definitions. No stored production workflow records are fabricated by fixtures.

The `catalog` native profile runs semantic catalogue validation and this AUnit suite. Its bootstrap single-check
profile and malformed set separators were corrected through public configuration revisions; arbitrary existing
profiles cannot be overwritten. Configuration checks require four separately named catalogue gates and all seven
implementation gates. The catalogue records the operator's threshold decision; it cannot manufacture qualification
evidence or activation authority.
The adapter can run native verification and native completion gates only for TASK-1200-01 and TASK-1200-02:

```text
tools/bin/phase12_native verify docs/phase12/task-catalog.json . docs/phase12/native-workflow.template TASK-1200-01
tools/bin/phase12_native verify docs/phase12/task-catalog.json . docs/phase12/native-workflow.template TASK-1200-02
```

The adapter moves accepted tasks to running before verification, records actual profile results, then uses native
completion gates. It does not use a manual completion waiver. All remaining programme tasks have a deliberately
failing implementation-pending profile and no source-write, network or integration permission. Their profiles and
authority must be configured through supported APIs as committed prerequisites and actual acceptance evidence become
available. Registration and catalogue verification do not certify Phase 12 implementation or production qualification.
Each VER receipt retains the actual child-command result references. These bootstrap tasks requested no model run;
their catalogue therefore leaves native model-execution identifiers empty.

`start-baseline CATALOG PROJECT TEMPLATE` starts only TASK-1200-03 after TASK-1200-01 has completed. It records a native
execution generation for the baseline audit and does not complete the task or claim that failing owner gates passed.

Baseline inputs follow `schemas/phase12-baseline-proof-v1.schema.json`: five exact producer commits and the native
Model Runner release-verification reference. The envelope contains no caller-provided verdict, command or path.

```text
tools/bin/phase12_native check-baseline-format PROOF
tools/bin/phase12_native check-baseline-bindings PRODUCER_PARENT PROOF
```

The first command validates bounded, duplicate-free version-1 JSON only. The second requires all five fixed repository
names to be clean roots at their exact commits, resolves the runner reference through its public verification API,
then checks all source bindings again. A missing, failed, stale or superseded runner receipt is refused. Neither
command completes the programme task or substitutes for the other producers' build, coverage, proof and release gates.
