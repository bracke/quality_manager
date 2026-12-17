# Mandatory consumer qualification

TASK-12C-06 uses the portfolio SDK in `tools/portfolio_sdk.gpr`.
The coordinator derives the required consumers from the reverse transitive
closure of the producer in the retained graph. This includes registered
test, build and tooling contexts. A producer absent from the graph fails.
A present producer with an empty closure still needs a retained report.

Call `Storage.Portfolio.Downstream.Qualify` with the exact producer,
candidate source view, graph generation and qualification request.
Supply a trusted independent checker. It receives each consumer, the
private overlay directory and a SHA-256 challenge covering the graph,
candidate, policy, consumer and closure fingerprint. The checker must
verify its own result, retain the underlying evidence and return its
unique reference, SHA-256, challenge and validity window. Only observations
valid at the request's evaluation time count. The coordinator trusts
this adapter to authenticate owner evidence. Never expose the callback
or witness construction to a coding model.

The check runs outside the coordinator write transaction. The SDK
revalidates each overlay after use and compares the registry, sources
and graph before and after the checks. Unsupported overlays, missing
or failed results, duplicate references and mismatched challenges leave
Impact unset. The overlay restrictions in TASK-12C-05 still apply.

`Storage.Read_Impact` returns the length-framed report for a matching
project and witness on the current graph. The coordinator stores the
report and its graph binding in append-only metadata and checks them
again when recording qualification, advancing the candidate and
processing integration authority. A newer graph invalidates the report.
Stores without a portfolio retain the existing independent Impact gate.
No grant or integration follows from this report alone. Concurrent
portfolio scheduling and fencing belong to TASK-12C-07.
