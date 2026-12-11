# Candidate reporting qualification

TASK-12A-08 is implemented on isolated owner branches as Ada Quality
`7f33114fa88f7070176d912d85239744ad5b5f59` and Ada Quality Summary
`d7cc6e7f7f8dcdb88bfe14308cbbde50c8c328ec`. Both main branches are fast-forwarded to the qualified contracts.
The native programme receipt remains pending; Phase 12 completion is not claimed.

`Ada_Quality.Reporting.Candidates` retains the full immutable candidate request from the same validated database
snapshot as its terminal measurements. Explicit reads require the exact expected native identity and a present
matching AQ manifest digest. The returned record includes the original request SHA-256 and the candidate marker.
Candidate allocation enumeration is separate from registered history and current/latest selection. Closing a
reporting session discards the retained bindings; storage schema 8 and persisted request encodings are unchanged.

`Ada_Quality_Summary.Repository.Candidates` returns a distinct candidate report containing that complete provenance,
the candidate's own classification and its indicator counts. It reuses the existing classification rules. Ordinary
Summary assessment reads, including callbacks, reject candidate IDs. Registered reports, aliases, history, trends,
regressions and portfolio totals retain registered-source selection. These additions expose explicit Ada APIs;
they do not introduce a candidate CLI command or weaken existing report schemas.

The acceptance case publishes a failing registered assessment and a passing candidate through supported owner
publication APIs. The candidate report passes all 33 indicators while the project and portfolio retain the
registered failure and original current/latest run. Wrong native identity, changed or absent manifest, registered
run IDs and missing evidence are rejected. Reopening retains both distinct facts. The first refusal test exposed
an Ada declaration-initialization exception that escaped Summary's error translation; the initializer now runs
inside the handled statement sequence, and the complete case passes.

| Check | Observed result |
| --- | --- |
| Normal producer AUnit | 67/67 successful |
| Normal Summary AUnit | 76/76 successful |
| Changed production and test compilation | explicit warnings-as-errors checks pass |
| Forced validation builds | both owners pass |
| AQ native coverage gate | 14,396/15,753, 91.38%; two complete invocations produce byte-identical summaries |
| AQ independent complete inventory | 14,474/15,851, 91.31%; all 209 sources, 65 required units, 84 compiled notes |
| Summary native coverage gate | 3,364/3,481, 96.63%; repeated collection byte-identical |
| Summary independent unique-line inventory | 3,360/3,477, 96.63%; all 50 sources, 27 required units, 38 compiled notes |
| Source fingerprints | AQ `6db8067b520f99a0`; Summary `1d9cdfdf5db27270`; extracted source archives match |
| Documentation | Summary's standard release invocation emits no diagnostics; AQ's new API has zero warnings |
| Summary SPARK proof | 67 checks: 56 proved and 11 flow/termination checks; zero unproved or justified checks |
| Independent release checks | AQ exit 0 with 67/67; Summary exit 0 with 76/76, documentation, proof and pin-free staging |
| Genuine default-model evidence | retained A07 candidate reads through both reporting owners with exact original request SHA-256 and unchanged database bytes |

The Summary native collector reports compiler text totals; the independent audit unions executable line identities
from every compiled JSON record. Its Filtering unit has four fewer counted lines than the native text totals.
Both raw views and the complete unique-line inventory are retained, and both pass the unchanged 90% requirement.
Summary's native toolchain fingerprint is `8aa63f395f967d43`; AQ's toolchain identity, also used by the independent
auditor, is `7a5b142391f2b96c`. These are different owner-defined encodings of the observed Alire-selected compiler.
AQ's independent inventory includes its C shim, measured at 51/71 lines, and every compiled production closure.

The real candidate remains `incomplete`, with 33 measured indicators. Its request digest remains
`ec46b9892c41e071a3a3987e09c7984ab3e3a2446c094d8a55f8b5179294f9a3`; the registered project remains `unassessed`,
with no current or latest run. This reporting check reuses the retained genuine default-model export and does not
claim another inference invocation or turn its nonpassing evidence into success.

AQ's source audit retains zero complexity violations, oversized units and long lines. The first added test routine
exceeded the complexity limit; its reporting assertions were split into a bounded helper. Summary's four existing
default-policy complexity findings are identical to the unchanged baseline, with none in the changed units. Existing
source waivers, old documentation warnings and known AQ package-renaming frontend diagnostics remain visible.
Alire selects GNAT 15.2.1 while GNATLS reports 15.2.0; the actual GNATprove version is 15.0.

The first AQ instrumented build refused changed generated Alire configuration while Summary's forced validation
build was still running. All configuration-generating builds were completed before the corrected coverage run.
That failed invocation is retained and is not qualified coverage evidence.

The first successful native coverage invocation cleaned its final raw counters before the manual copy completed.
Its interim snapshot measured 13,332/15,851 and is retained as unqualified diagnostic evidence. The unchanged full
coverage gate was rerun with a validation-only Ada observer using a task, protected stop state and the existing
process API. It retained settled counters throughout the run and its final collection. The second native invocation
passes, its complete summary is byte-identical to the first, and the independent final audit passes against all 84
matching notes and 79 retained counter files. No interim counters are used as qualified coverage evidence.

Qualification checkouts are under `/tmp/phase12-candidate-reporting-20261211/`. Source archives, matching raw notes
and counters, complete audit outputs, capture utility, normal and failed diagnostics, proof, documentation and
real-model reporting evidence are retained in
`quality_manager/obj/phase12-candidate-reporting-7f33114-d7cc6e7-20261211/`. All 1,235 artifact hashes verify.

| Source archive | SHA-256 |
| --- | --- |
| AQ `source.tar` | `711af23dc99de8d422865da34e7187e9a435851cb385d2835c01ac6a2852ec4b` |
| Summary `source.tar` | `7d9da2d2c9413f0eb492796241108cbfe0bfddfad7429f5d9874b598063c34c2` |
| AQ complete `gcov-summary.txt` | `964d2b57249a44a341912464e20e1de8de5673efc22bc4170294c8d468b93f19` |
| Summary complete `gcov-summary.txt` | `f6d039a146cbb39c636614cf7a1b8b0ab1090a023894d8c06d87543c75eada3e` |
| AQ independent release log | `ee54fbbcdb38b5f4568c9ad63c8dfdbb1b444c3bf91d7f339f41e3a1f9031f86` |
| Summary independent release log | `d87e9cf29747c488ac4293bb1dccc601c49a6ae8372c14022a9485b88ebf060d` |
| `observations.json` | `a1b183731df90827f29291d306be8edee37d2b96613f6a4813a5e438aa6433d0` |
| `artifacts.sha256` | `be9791af1d44ad972b314938686f6d2ddc68e6391c98e4474c01a6bc4db1feda` |
