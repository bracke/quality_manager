# Inspecting resource decisions

TASK-12D-13 adds a read-only command. Use the exact work identifier, queue
project key and resource class from the scheduler.

```text
quality-manager resources show --database PATH --work ID --project KEY --kind assessment
```

The other accepted classes are `agent` and `integration`. The output is a
version 1 JSON document with command `resources show`. The job digest
binds all three identities. The latest stored capacity decision includes
its normalized result, reason, UTC second and fence. A deferred decision
has fence zero. A missing decision is an error. Rejections before a job
reaches capacity evaluation, such as a busy scheduler slot or resolver
failure, do not produce a capacity decision.

The reservation is separate from the decision. It can be null, active,
expired-held or released. A charge includes its owner digest, generation,
expiry, memory bytes, disk bytes and worker count. An expired reservation
still consumes capacity pending reconciliation. A released reservation
can appear alongside a historical success. Neither authorizes dispatch.

The coordinator records fresh scheduler claims and their decision events
in the same transaction. Capacity deferrals append an event without a
charge. Inspection reads the event and reservation in one snapshot,
checks the coordinator-bound seals and rejects inconsistent evidence.
