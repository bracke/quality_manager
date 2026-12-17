# Local notification delivery

TASK-12D-04 delivers to the coordinator inbox and local event journal.
Use `Quality_Manager.Storage.Inbox.Delivery.Publish_Local` with a verified
message and the current UTC time. It works offline and needs no desktop,
mail account or web service.

The inbox retains the complete observation. The journal stores the severity,
kind, occurrence ID and evidence digest under `notice-local:<id>`. It
omits the raw observation, producer key and subject. The terminal event
is immutable. Delivery does not acknowledge the notification.

Call the same operation with the original message after interruption.
The stored local intent establishes the logical timestamp for the event
and receipt. Each write accepts exact replay. The final result requires
the matching local event and completion. A failed operation can leave
an inbox entry or an unfinished intent for reconciliation. This recovery
path applies only to the deterministic local journal.

The durable inbox AUnit case closes storage after reserving a local intent,
reopens it, completes delivery twice, rejects changed evidence and checks
the redacted event on a read-only reopen. A prior completion without the
matching journal event cannot prove delivery.
