# Separately authorized coordinator recovery

TASK-12A-15 consumes Model Runner's committed `qualified-recovery-v1` contract at
`7426951bb415483a68e9d097dd1ae78a69832ec1`. The original qualified integration request and its digest remain
compatible. Recovery uses its own 24-member request, 12-member claim, eight-member authorization and 25-member
native outcome. Current owner validation and outstanding gates are recorded in
[qualified-recovery-qualification.md](qualified-recovery-qualification.md).

## Independent preparation and authorization

`Recovery.Describe_Qualified` resolves existing coordinator work, its exact qualified integration, the immutable
original public native outcome, the candidate's final verification reference and an already acquired live
`project-recovery:` lease. It captures original-file identity and current native configuration through the
read-only SDK adapter. It returns a complete draft for review and exact digest approval. Description creates
no approval, prepared context, reservation, native authorization or source mutation.

The operator's separate approval uses action `qualified-recovery-v1`, the complete recovery request SHA-256,
the owning project and Improve plan revision, current effective protection policy, approver and finite validity.
An integration approval or protected-resource approval cannot authorize recovery. Existing administrative
approval APIs and the approval command retain operator decisions; no model-facing command accepts a context
or grants this authority.

`Storage.Prepare_Qualified_Recovery` independently resolves the exact original context, application outcome,
current candidate and immutable independent verification row. Work must remain `INTEGRATION_RECOVERY` and
the candidate must reference that exact final verification. The failure digest hashes the complete original
verification payload. The verifier's candidate revision must match the integrated native source, while its
measurement source must match the independently retained Ada Quality candidate source. These source domains
are checked separately throughout registered-source verification and recovery.

The original native request bytes, original integration outcome SHA-256, native execution tuple and integrated
source must all match independently retained evidence. The CLI's one final stdout newline frames the public
outcome; its native digest excludes exactly that newline and preserves every other byte.

An explicit recorded regression or a known negative Improve task result is required. Legacy verification
rows that say `verified` with zero recorded regressions omit freshness and comparability verdicts; they cannot
establish a negative result for automatic restoration. Such ambiguous evidence requires intervention.

Preparation and authorization check current complete policy, the separate exact approval and its revocation,
the actual producer clock and live recovery lease owner/generation. Immutable work and fence reservations
prevent reuse for another operation. The authority refuses substituted prepared requests. It does not open
the native project held by its caller.

The independent service is explicit:

```text
quality-manager authorize-recovery --database STORE --request REQUEST.json --format json
```

Both files must already exist at safe absolute unlinked paths. Recovery requests are limited to 524,288 bytes;
the original integration authority retains its 98,304-byte limit. Duplicate, extended and unsupported contracts
fail closed. Issuance is positive, expiry is exclusive and no later than 300 seconds after issuance or the
current grant/lease deadline. Still-authorized replays return the original decision and never extend expiry.

## Read-only native evidence

`integrations.model_runner_evidence` explicitly selects `qm_native_recovery_evidence`. Its default is empty;
missing configuration refuses draft evidence capture. The helper uses supported
`Qualified_Integration.Read_Authorization`, `Integration_Preimages.Read`/`Identity` and
`Configuration_Records.Read` APIs against a read-only native store. It never parses private native files,
issues a permit, infers an original file or implements restoration.

The version-one `native-recovery-evidence-v1` envelope contains exactly eight members: `schema_version`, `kind`,
`integration_operation`, complete `integration_request`, `preimage_sha256`, `configuration`, `issuer` and
`verifier_sha256`. The bounded consumer compares the complete original request with the independently retained
integration context. Metadata decoding grants no mutation authority; the native owner later rechecks the
actual current configuration, source, task, preimages and pinned verifier.

Build the SDK helper in the qualified producer's existing Alire dependency environment, with sibling source
checkouts selected explicitly:

```text
cd ../model_runner
alr exec -- gprbuild -P ../quality_manager/tools/native_recovery_evidence.gpr --subdirs=qm-a15-sdk
```

Its production source is under `src/native/` and participates in the complete production coverage inventory.
The separate project avoids changing Quality Manager's root dependency pins. The helper's coverage profile
uses separate object and executable directories and is selected with `QUALITY_MANAGER_COVERAGE=true`.

## Invocation, interruption and replay

`Dispatch.Recover_Qualified` persists complete intent and exact request/context bindings, invokes the existing
bounded direct-argument native adapter outside database transactions, and reconciles the actual native result.
It requires the explicit native recovery capability and `recover-qualified` command. There is no legacy apply
or generic undo fallback. As with qualified integration, an attached cancellation monitor that can reenter the
yielded store is refused before external invocation.

The native engine owns task failure, original bytes and permission restoration, physical journals,
compensation, ownership checks and undo provenance. The coordinator validates every public outcome member,
the original independent authorization and actual transport status. `restored` requires exit zero and the
exact original baseline. `aborted` and `intervention_required` require a negative native status. Both native
preparation and remediation verification remain `failed` in every outcome.

The coordinator retains complete original stdout and process status immutably. A lost response leaves a pending
journal; retry reconciles the native owner's immutable result. Positive, aborted and intervention outcomes have
matching terminal coordinator journal states. Terminal journals without their original receipt fail closed.

Historical reads and completed dispatch replay require no native executable, current grant or refreshed lease.
They return original bytes and deadlines without writing source. Maintenance consumes only independently
prepared recovery contexts for the exact failed work. Missing preparation leaves work failed and visible for
operator action. Restoration never promotes work to `VERIFIED` and never increments successful remediations.

Real-model safety qualification, native programme completion, production evidence and activation remain separate
gates. Scripted owner fixtures are interoperability evidence only.
