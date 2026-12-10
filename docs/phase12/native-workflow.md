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
tools/bin/phase12_native check-baseline-evidence PRODUCER_PARENT docs/phase12/baseline-proof.json
tools/bin/phase12_native verify-baseline . PRODUCER_PARENT
```

The first command validates bounded, duplicate-free version-1 JSON only. The second requires all five fixed repository
names to be clean roots at their exact commits, resolves the runner reference through its public verification API,
then checks all source bindings again. A missing, failed, stale or superseded runner receipt is refused. Neither
command completes the programme task or substitutes for the other producers' build, coverage, proof and release gates.

`check-baseline-evidence` additionally verifies the fixed committed SHA-256 receipt inventory, including the proof
itself, all five producers' retained qualifying measurements and owner checks, and the independent real-model
results. It repeats source and native-reference checks after the receipt audit. Receipt verification is separate
from executing those owner campaigns. Missing or changed artifacts fail; no caller verdict is accepted.
`verify-baseline` records this audit with the public native verification API as `phase12_baseline_frozen`, requires
the retained receipt to pass and remain current, and never changes implementation-task gates or permissions.
It refuses to replace an existing profile with different producer bindings. The absolute artifact paths in the
receipt inventory refer to the current qualification host; relocation requires a reviewed inventory change and
fresh native verification, while retaining the original receipt.

```text
tools/bin/phase12_native prepare-baseline CATALOG . TEMPLATE PRODUCER_PARENT MODEL_PATH
```

After qualification passes, this command revises only TASK-1200-03 through the public task API to use the
`phase12_baseline_audit` kind and the frozen receipt profile. Its seven gates are unchanged. The source-write grant
permits only `docs/phase12/baseline-audit.md`; specification writes, external process execution, child creation,
network use and integration requests are denied. All other implementation tasks retain their failing pending
profile and disabled source authority. The recovered blocked task returns to accepted with native history retained.
Headless execution still requires the explicit user-selected model and exact inspected task, policy, project and
source bindings. Preparing the audit does not execute or complete it.
The audit's model profile has a 16,384-token window, reserving 8,192 tokens for replies and subsequent turns and
4,096 for tool definitions. This avoids filling the default 8,192-token window with the programme context before
the audit can finish. The larger attempted 32,768-token allocation exhausted this host's GPU command memory;
the smaller prompt drops optional source excerpts while preserving mandatory context. It changes no sampling
setting, model identity, quality threshold or source permission. An explicitly cancelled bounded baseline audit
can be reopened through the public transition API for retry; its prior invocations remain retained.
Read authority is limited to the frozen baseline table and the audit document. The writer publishes that already
qualified snapshot; it cannot consume the large programme status or catalogue, or replace independent verification
with its own investigation. The native receipt profile still checks the exact producer evidence after publication.

After the work harness has captured the real audit-document change, the existing `verify` command also accepts
TASK-1200-03. It refuses an unprepared kind, different gates, or missing/multiple captured changes. A failed check
can be resumed against the retained artifact through ordinary native transitions; it records verification intent
before external checks and completes through all seven gates without a manual completion waiver. No additional
model invocation or fabricated change list is required to recheck work already captured by the harness.

Producer-reference checks restore Alire's outer release environment when called from `alr exec`: only leading
Alire-managed GNAT/GPRbuild path prefixes are removed. The producer's unchanged command selects its pinned tools
through its own `alr exec`. The native saved environment fingerprint must still match exactly; unrelated search
path changes remain stale-environment errors. Source mismatches and other applicability reasons are retained.
