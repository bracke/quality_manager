# Safety integration progress

TASK-12A-16 remains in progress. This record distinguishes a focused coordinator correction from complete
cross-owner, real-model safety qualification. It grants no integration, recovery or production authority.

## Failed native verification after application

The prior qualified coordinator returns a negative result before retaining the applied native identity in the
candidate and before advancing its work. The native outcome exists, but work remains awaiting integration and
its journal remains reconciling. A later maintenance cycle can schedule integration again; a generic stop cannot
advance a candidate because it lacks the required atomic evidence update.

The correction retains the application operation and exact native source, atomically advances work and candidate
to `Needs_Intervention`, and commits the application journal. Native verification failure still returns
`Negative_Result`, including historical replay. The committed journal records an application that actually
occurred; it never certifies verification success. Independent registered-source final verification remains
absent. Recovery still requires its separately approved, independently evidenced contract.

The regression fails against the previous production implementation. The corrected targeted component test
passes. Extended tests cover a lost native response, database close/reopen, immutable replay after expiry with
an unusable native executable, preservation of a later developer file, and absence of fabricated independent
verification. The native child responses in these component tests are explicitly simulated.

The focused correction passes the following owner checks:

| Check | Result |
| --- | --- |
| Strict root/test builds | Warnings as errors, pass |
| Complete normal AUnit suite | 34/34 groups, no failed assertions or unexpected errors |
| Fresh atomic instrumented AUnit suite | 34/34 groups, no failed assertions or unexpected errors |
| Complete production coverage | 13,291/14,690 lines; 172 sources, 47 required objects, 64 compiled notes |
| Read-only native SDK helper | Five-case acceptance passes; included in complete coverage |
| Applicable journal GNATprove | Three termination checks, zero unproved checks |
| Public GNATdoc | Exact existing 122-warning baseline, no new API warnings |
| Source audit | Exact existing 50/15/2/0/30 baseline, no new findings |
| Independent owner release checklist | Pass with the fresh complete coverage envelope |
| Actual native SDK/CLI/authority failure injection | Pass: application, failed native check, intervention, restart and negative replay |

The actual native failure bridge executes the native verification profile against an isolated external failure
marker after application. The original agent and upstream qualification witnesses remain explicitly simulated.
Its passing result does not establish a real-model remediation. The independent release check restores the
historical tracked coverage file byte for byte after using the new complete coverage envelope. A first programme
adapter test lacked two sibling repository paths; those setup failures are retained and are not qualification.

The compiled validation source fingerprint is `3a9d1971acbafdef`. Its archived source SHA-256 is
`d0f41667b7b96d94586abcbdf10b0af1e4a7e5e3e369e84f69c61a312e67764d`.
Subsequent receipt edits affect documentation only; all functional inputs are checked against the validation
manifest and complete coverage is audited again against final metadata. Evidence is retained in the owner's
ignored `obj/phase12-safety-integration-a16-20261213/` directory. No new schema or authority bypass is introduced.

## Open numerical finding

`P12-A16-NUM-001` remains open against the qualified Model Runner producer
`7426951bb415483a68e9d097dd1ae78a69832ec1`; it also reproduces on frozen A13 binaries. The existing integer
activation/four-bit-cache partition has 30 comparisons outside its unchanged numerical bounds.

A diagnostic narrowed the Phi3 Q8_0 plain eight-token case to a cache boundary. At element 15 of the first value
row, the independent reference input is `0.2414055794492643` and the integer production input is
`0.247397631`. With scales approximately `0.49093276` and `0.49097410`, these become four-bit codes 8 and 9.
That initial rounding difference is amplified in later layers. The trace establishes a quantization-boundary
crossing, not a demonstrated cache indexing or packing error. No production arithmetic, tolerance, matrix or
coverage population was changed. The reduced CPU-only diagnostic is not complete release evidence.

The required replay, substitution, expiry, regression and self-maintenance scenarios, actual real-model
cross-owner qualification, and the later production project/remediation counts and scheduled-day window remain
separate gates. Temporary diagnostics do not discharge them.
