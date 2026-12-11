# Candidate lifecycle persistence

TASK-12A-10's implementation is qualified at `b647b9d0043164ba2f4b208874eb7cb0dc617ec8`;
see [the separate qualification receipt](candidate-lifecycle-qualification.md).
The independent qualification producer belongs to the later protected-scope and qualification tasks. Component tests
explicitly simulate its receipts. No production candidate is approved by these fixtures.

Native remediation follows `Executing -> Awaiting_Candidate -> Candidate_Assessing -> Candidate_Verifying ->
Candidate_Qualified -> Awaiting_Integration -> Awaiting_Assessment -> Verifying -> Verified`. Negative final
verification enters `Integration_Recovery`; it cannot silently replan integrated code. These transitions remain in
the existing `Quality_Manager.Transitions` validator. Read-only measurement work goes directly from `Executing` to
`Awaiting_Assessment`; storage rejects that shortcut when an Improve task is present.

`Candidates.Evidence` retains the exact work, immutable payload digest, native project/task/revision/operation/source/
policy/generation/workspace/invocation, immutable candidate, manifest, original request, candidate assessment,
preliminary report, qualification receipt, integration operation, exact integrated native source and final
registered-source verification reference.
The schema is `schemas/candidate-evidence-v1.schema.json`. Unknown versions, duplicate or extra keys, wrong types,
malformed optional references and missing stage-specific evidence fail explicitly. Native generations are canonical
decimal unsigned 64-bit strings; the decoder additionally enforces the integer range. Text bounds are UTF-8 bytes.
The encoded record and audit envelope each have a 16,384-byte storage bound.

Status audit references identify observations and can differ from execution invocation identities. The dispatcher
uses the native owner's exact idempotent execution replay to obtain the retained execution result. It never uses a
changing status audit reference as a new invocation identity. Before integration it binds the same immutable result
again, while separately checking the current native workspace. Missing native outcomes remain explicit refusals.

`Storage.Advance_Candidate` atomically checks the current work generation, typed dispatch, original source, project
lease owner/fence and expiration against the later of caller and producer clocks. It preserves every established
evidence reference, changes the work state, advances the current candidate pointer and appends an immutable event.
The event identity length-frames the work, expected generation and transition with SHA-256. Exact committed replay
validates retained chunks and adopts the same result; substituted content under that identity fails. Generic writes
and generic work transitions cannot forge candidate progress or bypass its evidence checks.

Evidence and complete audit envelopes reuse the existing immutable 256-byte journal chunk codec and length-framed
SHA-256 references. Each transition owns new immutable chunks, so pointers can advance without overwriting history.
The work, pointer, event and all chunks share one transaction. External execution, replay, integration and assessment
occur outside transactions. Candidate reads validate the work binding, progress, retained history, complete chunks
and applicable independent qualification receipt in one snapshot.
Execution and integration dispatch reject expired requests against the producer clock before native calls. A future
caller clock cannot expire another coordinator's live project lease.

AQ's registered-source fingerprint and Model Runner's native repository fingerprint are separate owner domains.
The immutable work digest binds the former, and the native subject binds the latter. Storage requires both and
preserves each exact value; it does not compare the two strings. Post-integration native fingerprints are retained
separately from AQ candidate-source fingerprints and must match before final verification. Semantic freshness remains an independent
qualification decision. A read-only check of the genuine A09 native fixture confirmed this domain distinction;
it ran no model and performed no integration. Full native authorization and source-binding orchestration remains
the later A14 consumer's responsibility; this task qualifies lifecycle persistence and its guards.

`Candidate_Qualified` and subsequent success states require an append-only `Verification_Record` at
`candidate-qualification:<qualification SHA-256>`, with state `candidate-qualified-v1` and payload equal to
`Candidates.Qualification_Binding`. That function binds the exact completed candidate assessment and preliminary
report; it grants no authority. The independent producer must establish Native AND Freshness AND Scope AND
Protection AND Target AND Regression AND Impact before writing the receipt. A preliminary target pass alone cannot
advance to qualification. Unresolved consumer impact cannot authorize unattended integration.

Integration has a separate project lease. It validates the qualified subject before invoking the native integration
journal, then atomically retains the exact integration operation. Final verification uses that lease and persists its
independent verification record before adopting `Verified` or `Integration_Recovery`. No recovery state grants
rollback authority; authorization and exact integrated-source protection belong to the recovery task.

Coordinator schema 3 appends the new enum values without changing existing ordinals or row layout. Explicit writable
upgrade supports schemas 1 and 2, preserves installation identity, record keys and history, and publishes the new
metadata only after validating legacy rows. Schema-2 request chunks retain their original bytes and codec. Candidate
records or new candidate states in a legacy schema are incompatible. Read-only, implicit and unsupported upgrades
fail. Existing legacy integration states do not acquire candidate qualification during migration; the integration
dispatcher requires their missing exact provenance before any integration invocation.
