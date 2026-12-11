# Candidate assessment qualification

TASK-12A-07's producer implementation is committed as Ada Quality
`2cb2c57a9e2b376454975e0ca4b4d92519c20e53`, following native candidate producer Model Runner
`efe5dd86f706007d71b662d7fe6d2b61a6a32a5d`. Ada Quality main is fast-forwarded to the qualified contract. The native
programme receipt remains pending; this record does not complete Phase 12.

The public Ada API resolves an immutable `native-candidate-v1` export through the explicitly supplied qualified
Model Runner executable. It validates capabilities, native execution identities, sorted file descriptors, file
hashes, executable bits and original-source freshness. Tools run on a private copy. Registered path context and
solved dependencies remain authoritative, and the trusted caller supplies the registered effective policy.

Candidate execution reuses the existing assessment engine, allocation, fenced lease, heartbeat, recovery and
atomic terminal publication. Its immutable request binds the native identity, AQ manifest, candidate source,
policy, toolchain, dependencies, execution profile and producer executable. Exact replay preserves the original
run. The versioned candidate row kind requires its matching operation head without changing schema-8 table or
registered request encodings.

Registered history, latest selection, aliases, legacy publication and unscoped result enumeration exclude
candidate evidence. Legacy rendering refuses candidates. Explicit typed reads retain the candidate marker; the
durable receipt preserves its full request. The registered CLI still advertises `candidate_source=false`.

| Check | Observed result |
| --- | --- |
| Strict producer and test compilation | warnings-as-errors checks pass |
| Normal AUnit suite | 67/67 successful |
| Complete production coverage | 14,447/15,821, 91.31%; 207 source files, 64 required units, 83 compiled notes |
| Repeated independent counter audit | identical complete summaries and executable-line records |
| Source/toolchain fingerprints | `70dfdfc225f98ba5` / `7a5b142391f2b96c` |
| Independent release checker | exit 0; 67/67 tests, zero assertions/errors, release structure OK |
| New API GNATdoc | zero warnings; retained pre-existing warnings and package-renaming diagnostics |
| Proof applicability | no production SPARK unit; GNATprove not applicable |
| Unchanged Summary compatibility | strict build and 75/75 tests at `acccaf10fc7d15d7db9af4abf4dad64dab7bbbbd` |
| Actual default-model candidate | native export accepted; independent seven-boundary arithmetic grader passes |
| Actual candidate assessment | 33 indicators, eight nonpassing; exact replay and database reopening retain the receipt |
| Registered reporting on candidate-only database | zero passing projects; current/latest run absent; database bytes unchanged |

The full instrumented AUnit and CLI exercise completed before collection. The coverage driver's final collection
failed because the invocation redirected counters with `GCOV_PREFIX` while the collector read its original
temporary object directory. This failed collection is retained, not counted as a passing producer invocation.
Matching compiler notes were retained before cleanup. The independent complete-inventory auditor read those notes
with the actual redirected counters, validated every required production source, and repeated the collection with
identical line records. Its two measured summaries supply the matching coverage and stability evidence used by
the independent release check. No counters were fabricated or thresholds relaxed.

Fresh coverage evidence uses an explicit output directory shared by the collector and release checker. A missing
summary or stability file produces the existing stale-evidence classification and exit 2. Source freshness and
byte-identical summary/stability checks remain mandatory. Historical tracked coverage files are preserved.
Clean detached SDK worktrees and generated workspace locks replace temporary SDK symlinks whose canonical paths
correctly failed the staging containment check. Release manifests contain no local SDK path pins; CI checkouts
use the exact tested SDK revisions and the existing manual lock-update policy.

The genuine default Qwen4 run uses the user's unchanged model settings. Its first invocation produced an invalid
native final verification enum; the agent was failed and export correctly refused, despite the execution command's
core-verification success classification. One bounded retry with the required final-answer format produced native
candidate `c00884fb9a195e8e3d02bd18cace9b19476b520085275e77031666c4182e165f`. Protected files and all seven original
authored files remain unchanged. Export, status and execution replays are byte-identical. No candidate was
integrated. The separate AQ assessment's eight nonpassing indicators remain failures; completion is not compliance.

Alire selects GNAT 15.2.1 while the actual GNATLS banner reports 15.2.0; GNATprove reports 15.0. These observed
toolchain limitations are retained. The source audit reports zero complexity violations, oversized units and long
lines; existing reviewed waivers and unrelated broad-handler findings remain visible.

Qualification checkout: `/tmp/phase12-candidate-assessment-20261211/ada_quality`. Source archive, raw counters,
matching notes, both complete audit outputs, real-model positive and rejected evidence, limitations and logs are
retained in `quality_manager/obj/phase12-candidate-assessment-2cb2c57-20261211/`. All 1,157 artifact hashes verify.

| Artifact | SHA-256 |
| --- | --- |
| `source.tar` | `2f009385884273ff76d40fc691ceccf433ae8da7678f6564d6606141ec8b670d` |
| `coverage-evidence/gcov-summary.txt` | `03a2171ba2ade2537190b702969ed3e9c786470f3aac9bc2d576e2f5fde8e4e2` |
| `complete-coverage-audit/lines.tsv` | `96ce80ada4eefc3b609622777779d711f77eb62d4cd473bb8e3f7930b757986d` |
| `phase12-a07-final-independent-release.log` | `ee54fbbcdb38b5f4568c9ad63c8dfdbb1b444c3bf91d7f339f41e3a1f9031f86` |
| `observations.json` | `e5c419e3f39b7d068dd141a3a8311de54704aeace6626040c2ec02a7b7c776d2` |
| `artifacts.sha256` | `a6a3c1254f2795cce733c73e0c6aa5fede075f78f2ce4b07d61436871d4acd56` |
