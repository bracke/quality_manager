# Inspecting and acknowledging notifications

Run these commands against an existing Quality Manager database.
Read commands never initialize a missing database.

```text
quality-manager notifications list --database PATH
quality-manager notifications show --database PATH --id ID
quality-manager notifications acknowledge --database PATH --id ID --evidence DIGEST
```

The version 1 JSON response contains the command and a notifications array.
Use the occurrence ID and evidence ID from inspection for acknowledgement.
The response includes the qualified owner and subject, occurrence key,
severity, event kind and acknowledged flag. Raw evidence stays in storage.
List returns up to 1,000 pending entries. A larger pending set fails
explicitly. Inspect individual IDs to reduce the pending count.

Acknowledging requires write access. It records an immutable receipt bound
to the coordinator, occurrence and evidence digest. A different digest
fails without changing the pending list. Repeating an exact acknowledgement
succeeds. The original observation remains accessible through `show`.

Acknowledgement records that an operator saw the message. It never grants
approval, performs remediation, changes a work item or resolves a finding.
Use the appropriate owner workflow for those actions.
