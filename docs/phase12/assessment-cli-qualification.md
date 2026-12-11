# Assessment operation CLI qualification

TASK-12A-04's producer contract is committed and integrated as Ada Quality
`71ac77c0114fe0947b30c2cc6615151ace643de6`, following execution contract
`33803a1bf452269d6de8f8572a7e57bd4ec656ad`. The native programme receipt remains pending. Candidate execution and
Quality Manager's durable consumer are separate dependent tasks; this qualification does not complete Phase 12.

The `assessment-operation-v1` CLI provides `capabilities`, `request`, `start`, `status`, `recover` and `cancel`.
Request generation derives every binding through the existing owner API without allocating work. Start and recovery
use the producer executor and preserve the original operation, request, attempt and assessment run. Completion is an
execution classification; authoritative assessment evidence determines compliance.

Four shipped schemas define strict request, capability, receipt and error documents. Unknown contracts, duplicate or
extra members, invalid identities and missing bindings are refused. Fences and lease deadlines use canonical unsigned
decimal strings. The request input is bounded to 16,384 bytes. Database preflight refuses unsupported schemas without
implicitly migrating or creating a database. Competing callers retain the existing process-lock busy behaviour.

Real CLI tests cover request binding without allocation, exact replay, conflicting requests, cancellation, stale
fences, live-lease refusal, expiry and recovery with the same run, source drift, unavailable candidate execution and
schema-7 refusal without migration. A failed response destination after committed assessment publication resolves to
the same terminal receipt on retry, with one assessment history entry.

| Check | Observed result |
| --- | --- |
| Strict producer and test compilation | exit 0, warnings treated as errors |
| Full AUnit suite | 66 run, 66 successful, zero assertions/errors |
| Complete production coverage | 13,915/15,194, 91.58%, `gcov-production-lines-v3` |
| Source/toolchain fingerprints | `ae1a90e013065fe5` / `7a5b142391f2b96c` |
| Producer release checker | exit 0, 66/66 tests, `ada_quality release structure: OK` |
| GNATdoc | exit 0; new API has zero documentation warnings; existing unrelated warnings and package-renaming diagnostics retained |
| Proof applicability | actual `Checks.Declares_SPARK` result false; GNATprove not applicable |
| Summary compatibility | strict compilation and 75/75 tests at `acccaf10fc7d15d7db9af4abf4dad64dab7bbbbd` |
| Integrated main compilation | exit 0, warnings treated as errors |

Alire pins GNAT 15.2.1; the actual GNATLS banner reports 15.2.0. No threshold, test, permission or authorization gate
was relaxed. The unchanged complexity gate passes after the CLI handler was split into bounded routines.

The clean committed checkout is `/tmp/phase12-assessment-cli-20261211/ada_quality`. Fresh reports, observations,
complete logs and the committed source archive are retained under
`ada_quality/obj/phase12-assessment-cli-71ac77c-20261211/`. All sixteen inventory hashes verify. Generated coverage
reports were retained before their tracked historical versions were restored; no raw counter retention is claimed.
Main's unrelated CLI workspace remains untouched.

| Artifact | SHA-256 |
| --- | --- |
| `source.tar` | `c5ff9f5039b1d7f1832e1c0dd1b37ce9bdcc76fbea6bf818827c869708cc9cf3` |
| `observations.json` | `f3d1430bb750e74e7fd293fe51512051bb980d162f7a9bf8105cbbfb41ba3531` |
| `gcov-summary.txt` | `3ad3bab2d8698db22bdf0e88dfc1f29ce454a50f7fa7bdaeea63ded4065459f1` |
| `phase12-a04-release.log` | `6a93d295e246c4d9f0f911a319106129a84a2e65ef10a2ac2adad66c5c843d7b` |
| `artifacts.sha256` | `2e8684d321d680842bc1830a0395bec57993c90b770d0ba02953d3a8c612d513` |

TASK-12A-05 must now replace Quality Manager's legacy interrupted-check ambiguity with the qualified durable CLI,
persisting exact request bindings before invocation and reconciling the same operation across every journal boundary.
