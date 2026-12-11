# Durable assessment consumer qualification

TASK-12A-05's owner implementation is committed as Quality Manager
`3538cd97070abf42755911f6b266712dd2d12849`, consuming Ada Quality
`71ac77c0114fe0947b30c2cc6615151ace643de6` and `assessment-operation-v1`. Its native programme receipt remains pending.
This qualification does not complete Phase 12 or authorize production activation.

The coordinator validates owner-derived requests before persisting intent. Original producer requests and caller
contexts commit atomically in bounded, immutable 256-byte chunks with length-framed SHA-256 references. Missing,
changed or incomplete chunks fail explicitly. Schema 2 prevents legacy executables from replaying these intents as
ordinary checks; schema-1 migration requires explicit writable opt-in and preserves installation identity and history.

Restart resolves the same producer operation and assessment run. Live ownership defers within the current coordination
pass. Prepared, invoking, reconciling and committed boundaries retain the original request and logical attempt.
Maintenance reuses pending work and cycle identities and resumes finalization. Every adopted report must match its
run, project, source, policy and toolchain. Release lineage validates and pins the request chunks. Candidate observation
now obtains the owner's source fingerprint instead of presenting a Git commit as a source fingerprint.

| Check | Observed result |
| --- | --- |
| Instrumented full AUnit suite | 28/28 groups; zero failed assertions/errors |
| Complete production coverage | 9,886/10,968, 90.13%; 114 sources, 38 required production objects, 48 compiled objects |
| Source/toolchain fingerprints | `4439a6d4c508d9f8` / `7a5b142391f2b96c` |
| Validation | `QUALITY_MANAGER_WARNINGS_AS_ERRORS=true alr build --validation -- -f`, exit 0 |
| Applicable proof | Journal flow has zero errors/warnings; three termination checks; zero unproved |
| GNATdoc | exit 0, zero documentation warnings; existing `String_Vectors` package-renaming diagnostic retained |
| Release checker | exit 0, `Quality Manager release checklist passed` |
| Native adapter acceptance | 5/5 groups; separate from programme task completion |
| Real producer CLI | exact digest agreement; original run 1 retained after coordinator reopen and source drift |

The real CLI fixture retains its original source snapshot and published evidence. Its source fingerprint is
`1f7e0924defb7bce`, and request SHA-256 is
`29928b5760adb880c6a611ddb3f831b21162c592b9c234b2a1f360451371d4b5`. Execution completes while incomplete compliance
remains explicit; no quality-pass claim or production remediation count is inferred from this fixture.

Source analysis retains the baseline's fifteen file-level complexity findings, two oversized files and thirty broad
handlers. New file-level findings were removed through refactoring, with no new waiver. The maximum measured
complexity is 47, following baseline 55. These retained findings still require stabilization work.

The clean committed checkout is `/tmp/phase12-durable-assessment-consumer-20261211/quality_manager`. Reports, logs,
raw compiler counters, original real-fixture source, owner database, helper sources and source archive are retained in
`obj/phase12-durable-assessment-consumer-3538cd9-20261211/`. All 289 manifest entries verify. Coverage counts use the
28-group run; the later native adapter cases are separate. The audit needed a 64 MiB tool stack; its failed 8 MiB run
is retained and excluded. An initial build that applied global warning switches to dependencies and acceptance runs
with incomplete checkout context are also retained separately. The passing build applies the declared owning-project
warnings-as-errors setting and retains existing dependency warnings. No threshold, test or permission was relaxed.

The fresh coverage report was retained before restoring the tracked historical summary in the qualification checkout.
The source-only commit preserves main's generated native runtime changes. Alire pins GNAT 15.2.1; the actual GNATLS
banner remains 15.2.0. The independent real default-model baseline remains unchanged.

| Artifact | SHA-256 |
| --- | --- |
| `source.tar` | `31534a8e8c660053150429687d12ac49e39d83f59a9f29a352ce052082b361b1` |
| `observations.json` | `e961eb685caa3976799f31df872f37aa90a1f21c28a5bf1dc489d3c6600bd9b4` |
| `coverage-audit/gcov-summary.txt` | `fa8fa075d6a373b9ac228e396d9a8be3a925871093305c2381e349bdf044024e` |
| `phase12-a05-release.log` | `29cd15ee8840973bc6eabcf705405f5d864dd744d385cd171e5f50966d22726f` |
| `artifacts.sha256` | `48210732f949da4f0eda3fe4a6d5103803b2159d0d03e00f744867c34328e348` |

TASK-12A-06 exports immutable native candidates through the existing Model Runner framework. Candidate assessment and
the remaining integration and operational gates follow their declared dependencies.
