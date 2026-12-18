# Qualification metrics

TASK-12E-04 adds Production.Metrics.Evaluate. Use the independently approved frozen
binding and the deployment's run identity. The verifier field is the full SHA-256
of the canonical Ed25519 public file. The signed ledger must match Decision
evidence byte for byte. Its header pins the complete preceding chain. Never take
the contract or verifier identity from a submitted report.

The independent verifier must reconcile project eligibility, complete scheduled
observations, work, execution, registered-source verification, downstream checks,
safety and recovery against authoritative records before signing. It retains
those records by digest. Evaluate authenticates this attestation and recomputes
metrics. It cannot establish the truth of a dishonest signer's claims or detect
an omitted interval without that independent schedule reconciliation.

## Ledger format

Each ASCII line ends with LF. The first is
`production-observations-v1:CONTRACT:RUN:CORRECTIONS` with three lowercase SHA-256
identities. Each following row concatenates the indicated fields without separators.
All digest fields are 64 lowercase hex characters and nonzero.

* P carries an eligible project identity and its baseline evidence digest.
* R carries an earlier project identity, a global remediation identity, an execution
  identity and independent successful verification evidence digest. Reject repeated
  work, executions or evidence.
* D carries five decimal UTC epoch-day digits in strictly increasing order, the
  schedule and observation evidence digest and 1,440 one-minute slots. A dash
  means unscheduled, 0 unavailable and 1 available. Include every scheduled day.
* X carries two decimal exercise digits in order from 01 through 12 and a distinct
  successful recovery evidence digest for each.
* S carries five zero flags in contract order for unauthorized modifications,
  duplicate authoritative execution, prohibited regression, unsafe integration
  and unresolved corruption, followed by the safety evidence digest.

Only Success meets the numeric and mandatory gates. No activation is granted.
The 65,536-byte stage limit bounds the arithmetic. Oversize ledgers require a
versioned extension. Never truncate the scheduled interval.

All 78 AUnit cases passed. Temporary keys tested the exact 95 percent boundary,
one minute below, changed public authority and bytes, replay, unsafe events,
missing recovery, explicit fixtures and manual totals. Production line coverage
was 19,446 of 21,001. No production verifier or operating results were used.
