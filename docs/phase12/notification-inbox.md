# Durable notification inbox

TASK-12D-02 stores actionable [version 1 notices](notification-identities.md)
through `Quality_Manager.Storage.Inbox`. Call `Enqueue` with the original
producer, subject, occurrence and evidence alongside the notice. The
storage API checks the identity, severity and evidence before writing.
Routine successes belong in periodic summaries.

The existing coordinator schema stores an immutable event keyed by
`inbox:` and the occurrence digest. Its terminal flag protects the event
against edits. The notification remains pending. Length frames preserve
binary evidence, including newlines and zero bytes. The event header and
all 256-byte chunks commit in one transaction. The blob digest binds the
store UUID, occurrence and complete framed bytes. No schema upgrade is
required.

Concurrent identical submissions share one event. A conflicting retry
returns stale evidence and preserves the original. `Inspect` checks the
stored envelope and reconstructs the qualified notice before returning
any content. `Pending` scans at most 100,000 coordinator events and
refuses to return partial results on failure or caller limit overflow.
Both reads work on a reopened read-only coordinator.

The AUnit case **durable notification inbox** uses a disposable database.
It exercises concurrent writers, restart, binary evidence, unrelated
records, invalid inputs, a bounded scan and read-only refusal. This
contract grants no delivery, acknowledgement or remediation privileges.
