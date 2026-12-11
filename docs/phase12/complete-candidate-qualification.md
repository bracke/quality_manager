# Complete candidate qualification

TASK-12A-12 adds the coordinator-owned `candidate-qualification-v1` predicate and durable receipt. Qualification is
Native AND Freshness AND Scope AND Protection AND Target AND Regression AND Impact. Every gate retains its own
producer, state, exact subject/policy binding, resolvable evidence identity, evidence SHA-256 and finite validity.
There is no skipped or not-applicable state. Unresolved downstream impact blocks qualification even when native
verification and target acceptance pass. A model's completion claim or successful export cannot replace verification.

These are trusted owner-adapter observations, not a public input format for model claims. The native verifier,
source owners, authenticated Improve task scope, protection evaluator, Improve candidate acceptance, AQ comparison
and downstream qualifier supply their respective gates. Adapters must actually resolve and validate the owner
evidence before constructing observations. Upstream engines remain responsible for their own conclusions. A13/A14
provide the native authorization guard and complete adapter orchestration; this component does not advertise an
unimplemented upstream CLI or let a coding model issue its own verification.

Every witness binds `Candidates.Qualification_Binding`: immutable work, complete native execution, candidate and
manifest/request/source identities, exact completed assessment and preliminary Improve conclusion. The latter must
actually satisfy its target. The qualification policy binding wraps the exact opaque frozen work policy identity
in its own SHA-256 domain; it does not reinterpret or compare different upstream fingerprint algorithms. The whole
request digest additionally binds every witness, the exact project resource, coordinator owner/fence and validity.
Changing a gate, reference, policy, source, execution generation, timestamp or fence changes or invalidates it.

`Evaluate` derives all seven gate results and reports a deterministic failure. Only the complete conjunction emits
a qualification digest or validity. Unknown versions, states or producer values are compatibility errors. Missing,
negative, unresolved, future, expired, malformed and substituted evidence cannot qualify. Decision lifetime is the
minimum envelope/witness expiry, with exclusive expiry. The codec rejects duplicates, unknown/missing members,
wrong types, noncanonical unsigned decimal strings and oversized documents; the nested candidate codec is reused.

`Storage.Record_Qualification` rechecks the producer clock, exact retained candidate, immutable work/policy,
current candidate pointer/generation and live project execution lease before publishing. The envelope cannot outlive
that lease. The passing receipt, complete evidence header and every 256-byte immutable evidence chunk commit in
one transaction. Exact replay adopts the same evidence; failure never publishes a partial receipt or partial chunks.
Storage retains at most 16 KiB of canonical complete qualification, refusing larger input rather than truncating it.
The parser bounds input at 64 KiB. No transaction remains open over an upstream call or source operation.

Generic writes cannot create or replace `candidate-qualification:` or `qualification-evidence:` records. Candidate
reads and qualified progress require the complete immutable evidence, not merely the old A10 binding header.
Before qualification or awaiting integration, the complete predicate must still be current. Later integrated/final
states retain the historical evidence without treating an expired authorization window as renewed authority.
`Read_Qualification` verifies complete historical evidence and supports read-only inspection after expiry; it grants
no integration capability. No historical header is grandfathered into complete qualification by migration.

The native integration guard must independently recheck authority and current inputs immediately before effects;
the coordinator consumer must recheck actual owner evidence, protected grants/revocations, freshness and fence.
Public Ada records or a previous `Qualified` flag are not capabilities. Recovery and reauthorization remain bounded
and explicit; this task grants no destructive recovery, policy expansion or production activation.

Tests deliberately simulate independent owner receipts for component coverage. They do not qualify real downstream
impact or a real candidate integration. Actual whole-pipeline safety evidence belongs to TASK-12A-16. The published
schema describes normalized syntax; syntax validation alone never grants qualification.
