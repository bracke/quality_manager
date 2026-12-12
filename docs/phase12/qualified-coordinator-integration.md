# Qualified coordinator integration

TASK-12A-14 consumes `qualified-integration-v1` from model_runner commit
`116b7d2352f50824ab1ce8c41ebf33bc41e1956d`. The producer's
`docs/qualified-integration.md` and `docs/qualified-integration-v1.schema.json`
define the native wire contract. Coordinator component fixtures simulate owner observations;
they do not establish A16 real-model safety or production qualification.

## Admission and dispatch

Trusted owner adapters supply `Integration_Contexts.Context`: the exact native execution tuple,
complete baseline and sealed candidate inventories, explicit global and project permission maps,
exact protected-resource approvals, and a separate integration approval. There is no CLI for
accepting a model's context or witness packet. The context codec refuses extensions, duplicates,
inventories exceeding 10,000 files, and payloads exceeding 8 MiB; evidence is never truncated.
Inventory completeness remains the independent capturing adapter's responsibility.

`Storage.Prepare_Qualified_Integration` rechecks the complete current qualification, active native
task mapping, independently recomputed protection decision and its original witness, exact live
approvals, and the original project-execution lease owner and generation. It atomically retains
the complete immutable context, one operation per qualified fence, and an index bound to the
work identity and qualification digest. The integration approval has action
`qualified-integration-v1` and binds the exact native request digest; resource approvals alone
cannot authorize application.

`Dispatch.Integrate_Qualified` persists the exact claim and context digest before invocation.
The existing persisted and reconciliation entry points require this prepared context and invoke
the same qualified path. Missing qualification or capability is a refusal. Dispatch never
acquires a replacement execution fence and never falls back to native legacy integration.

## Independent authority

Configure the native execution policy with the absolute pinned coordinator executable, its SHA-256,
issuer, and an existing coordinator database outside the governed project. Native model_runner
invokes:

```
quality-manager authorize-integration --database /absolute/coordinator.database \
  --request /absolute/native-request.json --format json
```

This command accepts only its exact options, loads no project configuration, and works with an
empty inherited environment. It requires existing regular files with no symlink components,
bounds and validates the request before opening the coordinator database, and never opens the
native store. Successful stdout contains only the original authorization JSON and a newline.

The authority repeats atomic live admission at producer time. Its expiry is the earliest of
qualification, witnesses, approvals, execution lease and 300 seconds. Expiry is exclusive.
Replays recheck live authority and retain original decision bytes, issuance and deadline;
they cannot refresh an expired operation. The native request digest uses the producer's raw
length-framed record format, separately from coordinator identity framing.

The database SDK holds its process lock for the lifetime of an open handle.
`Storage.With_Independent_Writer` therefore closes that handle around external invocation while
retaining coordinator serialization, then reopens the same path and installation, including after
callback exceptions. No database transaction spans external work. A task-local process fence
that might reenter the same store is refused before handoff with `qm.integration.fence-monitor`.
Supporting such callers requires an independent cancellation monitor; this path does not disable
or replace their fence.

## Outcomes and evidence

The coordinator validates every outer native outcome binding and its nested snapshot and retains
the complete immutable outcome before advancing work. The native current snapshot can have no
active workspace after application; the outer outcome independently binds the ended workspace.
The returned snapshot normalizes that workspace only after both representations are validated.

Application advances to `Awaiting_Assessment`. An unavailable native final verification stays
unavailable, and no application result creates independent remediation success. Failed native
verification retains negative evidence and requires the separately authorized A15 recovery path.
Completed replay reads the historical outcome even after authority expiry and does not reapply
source or overwrite later developer changes. Independent registered-source assessment and Improve
verification remain necessary. Their separate verification lease cannot authorize native application.

Release provenance pins qualification, original authority, complete context, outcome, approvals,
and exact journal bindings. Authorization records are events, not successful verification records.
Existing evidence budgets remain enforced; oversized provenance is refused without truncation.

## Storage compatibility

No database table or schema-version migration is introduced. New integration namespaces are
protected from generic writes. Work records optionally retain `protection_policy_digest`, which
is distinct from the upstream quality policy fingerprint in `effective_policy_digest`. New plans
freeze the strict default protection map. A complete qualification binds both policy domains.
Legacy records omit the optional field and retain their original encoding and qualification
binding; missing permissions are never inferred or backfilled into old work.

Qualification results and exact-source coverage are recorded separately after all owner gates pass.
