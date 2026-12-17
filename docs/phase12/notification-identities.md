# Notification identity and severity

TASK-12D-01 defines version 1 of `Quality_Manager.Notifications`.
A producer supplies three durable keys, each 1 to 256 printable ASCII
bytes without spaces. Use the producer instance, qualified subject and
original event occurrence. A retry must reuse those keys. A fresh event
for the same subject needs its own occurrence key.

| Event | Severity | Handling |
| --- | --- | --- |
| Routine success | Informational | Periodic summary only |
| Approval required, capacity deferred | Warning | Operator attention |
| Assessment failed, regression detected, backup failed | Error | Investigate failure |
| Service unavailable, integrity failure | Critical | Urgent investigation |
| Critical security incident, authorization violation | Critical | Immediate investigation |
| Unsafe integration, exhausted attempts | Critical | Immediate investigation |

`Define` uses the tagged length framing in `Identities.Canonical_Digest`.
The SHA-256 input fields in order are the text `quality_manager.notification`,
numeric version 1, the uppercase Ada event literal, owner, subject and
occurrence. Changing a literal requires a contract revision. For
`APPROVAL_REQUIRED`, `qm:1`, `project:2` and `event:3` the expected ID is
`80f2f63d4f6c83e0a2faf7e83f5ebc649a3849d68b6d3545bc9f2702ede1dea5`.

The evidence ID uses the same framing on `quality_manager.notification.evidence`
and the exact observation bytes. Provide nonblank evidence of at most
65,536 bytes. The event identity remains stable when those bytes change.
`Verify` recomputes both digests against independently supplied inputs.
A changed observation gives stale evidence. A changed identity or severity
gives an integrity error. An unsupported version gives a compatibility
error. Source authenticity remains the caller's responsibility.

These functions have no shared mutable state. They neither store nor
deliver notices. Inbox persistence begins in TASK-12D-02. Acknowledgement
cannot grant approval or authorize remediation.
