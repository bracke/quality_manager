# Signed qualification reports

TASK-12E-05 adds Production.Reports.Export_Report and Verify_Report. Both recheck
the [signed observations](qualification-metrics.md) and resolve all seven stored
receipts from the frozen contract. The report includes the run, complete binding,
contract digest, receipt and evidence digests, exact counts and minute totals.
The version-one JSON always denies activation.

Use Export_Report only in an authorized verifier context with the independently
pinned Ed25519 key. The public file SHA-256 must match the key derived from the
private seed. The signature covers the SHA-256 of the rendered bytes in memory.
The existing create-only file writer publishes a report followed by a detached
.sig sidecar. The two files are individually create-only. Treat any partial pair
as unusable and retry at a fresh path. Protect the output directory from other writers.

Give the independent reader the approved binding, run, ledger with signature,
public key and access to a consistent stage store. Verify_Report reconstructs
the expected report, checks the detached signature, exact public key and digest,
and rejects a signed substitute. It needs no signing secret. No report can
authorize service activation, integration or external distribution.

All 78 AUnit cases passed with 19,503 of 21,061 production lines covered. Ephemeral
fixture keys exercised export, verification, key substitution, existing output,
missing signature, validly signed altered bytes and a below-threshold refusal.
No real operating results were signed.
