# Native source inventories and stored-task scope

`Integrations.Runner.Source_Inventories` obtains complete original and candidate file inventories through an
explicitly configured trusted native SDK executable. It returns a private report containing source facts. It
constructs no qualification witness and grants no integration authority. The other predicates, authenticated
source correspondence, current policy, protected grants and live fencing remain independent obligations.

Build `tools/native_source_inventories.gpr` against the qualified full Model Runner project in its Alire
environment. The helper accepts `--project PATH --candidate SHA256 --format json`. It reads and rehashes the sealed
candidate, validates its active native execution, captures the entire original source through `Inspect_Source`,
and projects the entire candidate through `Inventory_Of`. It repeats both source checks and native ownership
validation before emitting any output. Every path, full file SHA-256, byte count and individual executable bit
comes from the native owner; no caller manifest or model assertion can supply them.

Active ownership requires the native owner's ordinary exclusive store lifecycle. Opening can refresh lock
metadata or recover previous owner work. As with the native verification helper, any reported recovery change
refuses evidence in that invocation. No new transaction, model execution or integration is staged. Successful
component inspections are checked against complete primary native-record snapshots.

The closed `native-source-inventories-v1` response binds the exact canonical project directory, candidate, native
project/task/generation/workspace/invocation tuple, resolved export root and both complete inventories. The
normalizer rejects duplicate or extra members, unsupported versions, partial arrays, unsafe or unsorted paths,
duplicate files, invalid hashes, negative or oversized lengths and invalid executable masks. Bounds are 10,000
files, 256 MiB per file, 1 GiB per source inventory and 16 MiB for the complete transport. Exhaustion refuses the
observation. Every refusal clears both inventories, the payload and the evidence identity.

The output uses protection inventory version two. Opaque AQ fingerprints and native SHA-256 snapshots retain
separate roles:

| Value | Source identity | Manifest identity |
| --- | --- | --- |
| Original protection inventory | Original AQ identity supplied by the trusted freshness caller | Complete native original inventory SHA-256 |
| Proposed protection inventory | Exact retained candidate AQ source identity | Exact retained AQ candidate manifest |
| `Native_Source_Digest` accessor | Selects original or candidate native source | Native inventory SHA-256, distinct from the AQ manifest |

Assigning an AQ identity does not verify its correspondence. The source-owner freshness adapter must independently
revalidate the actual registered source, resolved AQ subject and complete request inputs. The private report's
identity binds the entire native response, exact coordinator candidate subject and assigned original AQ identity.
It is observation evidence, not proof that the source will remain unchanged at integration time.

`QM_Candidate_Scope`, built through `tools/candidate_scope_tests.gpr`, is an optional typed Improve adapter. It
opens Improve state read-only, loads the exact specified plan revision and matches its complete owner content
fingerprint. It resolves the exact task and its dependency-qualified contract, then compares every file in both
complete inventories. Additions, removals, same-size edits and executable-mask-only changes each count as a changed
path. Every changed path must occur exactly in the task's authorized `Relevant_Files`; a directory name grants no
implicit recursive permission. Out-of-scope paths remain a complete sorted negative conclusion. Missing plans,
tasks, substituted content, absent reports and unsupported inventories refuse. There is no latest-plan fallback.

The existing `Protection.Validate` inventory validator is shared by the adapter. Structural validity and a digest
cannot establish completeness: only the independently authenticated source capture supplies that fact. Scope
evidence alone cannot replace freshness, protected-resource approval or any other qualification predicate.

The full native SDK and Improve's intentionally smaller framework project cannot occupy the same GPR closure.
Native capture therefore runs in its separate owner executable; scope uses Improve and the coordinator's typed
normalized inventories. No upstream execution engine, native schema or alternative hashing engine is introduced.

Tests cover the closed transport, all native identity substitutions, exact replay, partial-data clearing and
malformed and bounded inputs. The scope component uses actual public Improve persistence and actual fixture bytes
and modes; its native inventory metadata is explicitly simulated. The actual native SDK fixture takes the
verification helper as its first argument and the source-inventory helper as its second. Run it with only PATH,
matching coordinator dispatch. It compares every exported native entry with the typed owner snapshot, checks an
actual `0751` to `0750` change, rejects changed active/sealed sources and preserves primary native records. Its
coding agent, headless journal and AQ/Improve references remain simulated component inputs. These tests do not
satisfy the real-model A16 scenario or any production qualification count.
