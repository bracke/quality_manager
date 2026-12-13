# Source owner bindings for coordinated work

Coordinated planning explicitly requests Improve's `--bind-sources` option. Its
`planned-source-binding-v1` object binds the AQ assessment source, Improve working
source, native source, native project and native execution policy. The three source
values remain opaque identities defined by different owners. They are never compared
across roles or converted into one another.

Planning checks the assessment source against the selected AQ baseline and the working
source against Improve's plan field. The canonical complete binding is retained in the
work item. Storage retains a domain-separated SHA-256 reference in the optional
`source_binding` field. The complete canonical binding and exact finding identities use the existing
immutable chunked blob storage. Long finding sets are represented by a fixed marker
in the work row and resolved from the same content address. The work row, binding descriptor, and chunks commit in one
transaction; a refused work row leaves no orphan binding. Readers verify the content
address, chunk integrity, contract and AQ baseline before supplying native identities.
This supports real work records within the 4096-byte database page without changing
the database format. Work digests include the reference and therefore bind the entire
immutable owner snapshot. Existing legacy payloads are
not rewritten and remain readable; a missing binding cannot authorize new execution.

Queueing and execution inspect the published native task and compare its source,
project and execution policy with the corresponding frozen native identities. AQ's
`planned_source_fingerprint` retains its assessment role for protection and release
logic. Missing or substituted evidence refuses before native execution or a state
transition. Existing candidate verification, independent qualification, integration
and recovery authority remain mandatory.

Planning replay resolves existing work and verifies its complete immutable content
instead of saving its initial lifecycle state again. Guarded publication, queueing,
blocking and intervention progress remain unchanged, including their generations
and events. The resolved binding address is checked before comparison. Different
plan content, findings, native policy or other immutable fields remain an integrity
failure; concurrent creation may only adopt the same complete work. Generic storage
writes and lifecycle transition permissions are unchanged.

This change is an A16 acceptance candidate, not completed programme or production
qualification. Its regression fixtures are simulated owner observations. The separate
isolated real-model candidate and supported owner handoff evidence retain their actual
identities, histories, and qualification limitations.
