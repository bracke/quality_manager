# Registered assessment execution qualification

TASK-12A-03's producer contract is committed and integrated as Ada Quality
`33803a1bf452269d6de8f8572a7e57bd4ec656ad`, following preparation contract
`0ef5f1f7ebfbb6e1601c3bd73db827cbe454aa35`. This is owner implementation qualification; the native programme receipt
remains pending. It does not complete Phase 12, authorize production activation or implement candidate assessment.

## Resulting behaviour

Registered-source operations retain their original request, database UUID, allocated run and logical attempt across
replay and recovery. Claims use producer-sampled UTC milliseconds and bounded leases. Renewal preserves the fence;
expired takeover records interruption and acquires a strictly larger fence. Stale workers cannot renew or publish.
The executor uses the existing `Checks.Assess` engine outside transactions, with an Ada heartbeat and independent
source, policy, selected-toolchain, recursive dependency and complete-profile checks before and after work.

Terminal publication reuses the shared assessment publisher and commits its evidence and terminal operation event in
one transaction. A redundant canonical head and length-framed SHA-256 event chain detect lost or changed history.
Terminal evidence binds the exact persisted assessment rows; later aliases remain separately validated append-only
labels. Publication rechecks the active registered project within its write transaction. Missing evidence and binding
drift retain explicit failure; execution completion does not assert indicator compliance.

Schema 8 retains the ten-table layout and annotates strictly validated schema-7 prepared allocations with journal
heads. Migration rollback preserves prior bytes and identities. Legacy publication/interruption/recovery guards remain
in place. The existing policy fingerprint's canonical Ada decimal image, including its leading blank, is preserved
byte-for-byte; noncanonical whitespace and control characters remain invalid.

## Observed gates

| Check | Observed result |
| --- | --- |
| Strict producer and test compilation | exit 0, warnings treated as errors |
| Full AUnit suite | 64 run, 64 successful, zero assertions/errors |
| Complete production coverage | 13,586/14,854, 91.46%, `gcov-production-lines-v3` |
| Source/toolchain fingerprints | `e85a2518cc5a531c` / `7a5b142391f2b96c` |
| Producer release checker | exit 0, 64/64 tests, `ada_quality release structure: OK` |
| GNATdoc | generation exit 0; new contracts have zero documentation warnings; existing unrelated warnings and package-renaming diagnostics retained |
| Proof applicability | actual `Checks.Declares_SPARK` result false; GNATprove not applicable |
| Summary compatibility | strict build and 75/75 tests at `acccaf10fc7d15d7db9af4abf4dad64dab7bbbbd` |

GNAT remains pinned by Alire to 15.2.1; its actual GNATLS banner reports 15.2.0. No quality threshold, permission or
authorization gate was relaxed. The real default-model baseline qualification remains separate and unchanged.

SAFE-01/02/03 cover durable identity, conflicts and concurrent preparation. SAFE-04 has an injected failure after the
publication transaction commits and before its API response, followed by reopen and exact terminal replay; no second
assessment is allocated. SAFE-05 covers fence/expiry refusal and recovery ownership. SAFE-06 covers genuine schema-6
catalog rollback and nonempty prepared schema-7 migration rollback/retry. A real bounded Ada child process crosses a
heartbeat interval while the executor's durable deadline advances and its fence remains unchanged. Alias integrity
has a public-API failing probe followed by its passing regression. No actual operation CLI is advertised yet.

## Retained evidence

The clean committed qualification checkout is
`/tmp/phase12-assessment-execution-20261210/ada_quality`. Its fresh reports, complete logs, observations and committed
source archive are retained beside main under `ada_quality/obj/phase12-assessment-execution-33803a1-20261211/`.
Generated coverage reports are excluded from the commit; their tracked historical versions were restored only after
the fresh measured reports were retained. No raw counter retention is claimed. Main's unrelated CLI workspace remains
untouched.

| Artifact | SHA-256 |
| --- | --- |
| `source.tar` | `002859e13b3ab3285d61fccd4756cbfad826c72da5addee44a182cd5c569fff1` |
| `observations.json` | `c94d21d115c2a6dc64e7e2a6c1b06e203cef78557b1d424242cb55f568d36b13` |
| `gcov-summary.txt` | `6c4b8e01f5a89f110f1d88695ac8d02f9ff48d91fb4ea0ae3fb641a7a4b87416` |
| `phase12-a03-final-release.log` | `c378ab33b89e5435ab14a69a5a17b8da583ef399c37efcbbe5843274d6d1642c` |
| `artifacts.sha256` | `c69e87330f18fe4af91d678501e73ed32dd08b3694ce12f42653b41753d7b9ab` |

The next producer task is TASK-12A-04: strict versioned capabilities/start/status/recover/cancel CLI contracts. QM's
durable adapter and candidate qualification remain dependent tasks, with their own eligibility and authorization.
