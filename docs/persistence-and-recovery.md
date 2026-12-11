# Persistence and Recovery

The coordinator maps the specification’s fourteen logical record kinds onto one native Database typed table. Each row
has a generated physical identity, globally unique logical key, record kind, normalized state, typed JSON payload,
terminal marker, and fencing generation. Secondary indexes cover logical key, record kind, and state. The strongly
typed facade currently owns the records needed by the first remediation loop; later workflows use the same envelope
without changing its physical schema.

Schema metadata contains a durable installation UUID. Opening an existing store validates that identity and the exact
schema version. A newer schema is a compatibility error; unknown or corrupt files are rejected without repair.
The current coordinator schema is 2. Schema 1 requires an explicit writable
`Storage.Open (..., Upgrade_Schema => True)` call. The upgrade validates existing rows, preserves the installation
UUID and history, and publishes the version marker in one transaction. Ordinary and read-only opens never migrate.
The new version prevents an older coordinator from treating a durable assessment intent as a legacy check.

Work transitions are compare-and-set operations. The new work state and append-only event commit in one database
transaction. Terminal work cannot be reopened. Active dispatches use the global remediation identity as their unique
logical key, preventing duplicate physical execution across workflows.

Mutable project, campaign, target, and release records advance their fencing generation only when content changes.
Replaying identical current state is a no-op, so recovery does not manufacture a new generation.

Execution attempts carry an explicit positive sequence number. Stores created before this field was introduced are
read compatibly as a single attempt numbered 1; subsequent attempts use the new dispatch-and-sequence-derived
operation identity. Historical attempt records remain append-only and are not rewritten during this logical migration.

External operations follow a durable journal:

| Persisted state | Restart action |
| --- | --- |
| Prepared | Revalidate, then invoke |
| Invoking | Query the external operation identity |
| Reconciling | Adopt the confirmed result |
| Committed | No action |
| Aborted | Preserve failure evidence |
| Needs intervention | Escalate without retry |

Recovery scanning is bounded. Lease acquisition and renewal require the caller’s observed generation and a strictly
larger new generation, so an obsolete owner cannot renew after another owner advances the fence.
New Ada Quality assessments use `assessment-operation-v1` at producer revision `71ac77c`. The coordinator asks the
owner to derive the immutable request, validates its database/project/path/source/policy/toolchain identities, then
persists the exact producer request and original coordinator context before invocation. Both documents use bounded
256-byte chunks in protected metadata rows. Length-framed SHA-256 references bind their exact bytes. The prepared
journal, references and all chunks commit atomically; missing or changed chunks are integrity failures.

Recovery queries the same caller operation. Absence starts the original stored request; allocated work resumes through
the owner's recovery action; completion adopts the original assessment run. Live ownership remains a bounded deferral.
No recovery path derives a fresh request, logical attempt or replacement cycle. Every receipt must match the complete
stored request and its SHA-256, with explicit state, ownership and unsigned fence validation. Assessment reports must
also match the exact run, project, source, policy and toolchain. Execution completion is separate from compliance;
incomplete assessment evidence remains inconclusive. Maintenance reconstructs pending work from its original context
and resumes finalization after interruption. Release lineage validates and pins the immutable request chunks.

Legacy assessments without a producer request retain their conservative recovery behaviour. A crash without a durable
run identity requires intervention. For an older ambiguous invocation, `reconcile-assessment OPERATION RUN` recomputes
the complete original intent from
the work identity and supplied assessment. An exact match is adopted. A confirmed run with different source, policy,
or toolchain evidence is recorded as an aborted journal operation and blocked work; it is never relabeled as current.
Improve plan generation is bound to an explicit assessment run. Improve's deterministic storage returns the existing
plan for the same exact evidence, so replay from `Invoking` is idempotent; reconciliation reloads the recorded plan ID
and revision before recreating any missing approval-gated coordinator work.
