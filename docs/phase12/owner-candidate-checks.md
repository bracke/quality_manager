# Independent candidate owner observations

`QM_Owner_Candidate_Checks` is an optional typed adapter producing Freshness, Scope, Target and Regression
observations for one exact retained work item and candidate. Its private report has no public constructor or
decoder. Native, Protection and Impact remain missing. Report presence is not qualification or authorization.

The upstream revisions are Model Runner `90aa33db00e326748927bf56958ff021385107f0`, Ada Quality
`1044ec48723ab8363f3ae49d0cbfff8ac2d1757e`, and Improve
`81f7e2a3dbc84ee9d5cca97b8e227e5a5eb0193c`. Native capture uses its separate full-owner executable; the Improve
adapter uses the smaller framework project. The GPR closures remain separate.

`Inspect` requires existing coordinator, Improve and AQ databases, an exact work identity, explicit trusted native
executables, and inherited operator policy and settings. It opens the databases read-only and refuses absent
stores before creating state or invoking native tools. It resolves the retained candidate in `Candidate_Verifying`,
the exact originating plan revision and task, its complete content identity, and the retained source-binding
sidecar. There is no latest-plan, latest-assessment or caller-supplied witness fallback.

Freshness recaptures all five source-binding roles before and after observation. Improve's working-source identity
includes every individual executable bit. Opaque AQ source identities and complete native inventory SHA-256 values
retain separate roles. AQ's owner API must resolve the exact candidate, completed assessment operation and complete
matching request inputs. Native capture independently checks original source, sealed export and execution ownership.

Scope compares both complete inventories against the exact stored task contract. Target comes from actual
candidate-only Improve acceptance. Regression compares the exact registered baseline and candidate through AQ's
comparison API. Negative conclusions remain rejected witnesses rather than becoming success through report presence.

Before returning, the adapter repeats source capture, the complete AQ comparison and the coordinator work and
candidate reads. Changed payloads, generation, source, policy or owner evidence refuse the observation. The actual
clock must remain within the original 120-second window; rechecking never extends its deadline. Native capture uses
the ordinary exclusive lifecycle and recovery-change refusal described in
[native-source-inventories.md](native-source-inventories.md).

The bounded audit payload retains the complete candidate and native capture, all four witnesses with identities,
times and deadlines, the complete scope conclusion and rejected paths, and the comparison conclusion. It grants no
source mutation authority and writes no assessment history or coordinator transition. Absent and refused reports
expose no candidate or inventories and return missing witnesses for every gate.

After all seven gates independently pass, the caller retains the measured candidate with the actual preliminary
acceptance references using `Record_Qualification`, then uses its receipt in the fenced transition to
`Candidate_Qualified`. `Candidates.Preserves` protects measured provenance. A same-state advance cannot replace
receipt persistence. Protection approval, downstream evidence, native verification and live fencing remain separate.

The scope and owner test projects import `tools/candidate_owner_sdk.gpr`, which compiles each optional production
adapter once. Both executables consume that same object and coverage record; duplicate compilations do not inflate
the measured source population.

Build `tools/owner_candidate_checks_tests.gpr` and the separate `tools/owner_native_fixture.gpr` in the qualified
Alire environment. Tests take the native fixture executable, trusted native CLI and source inventory helper, with
only PATH, matching dispatch. They exercise actual AQ assessments/comparison, Improve plan approval/publication and
candidate acceptance, native capture, replay/database preservation, missing evidence, policy substitution, source
edits and executable-mask drift. The coding agent is explicitly scripted and the configured authority explicitly
denies integration. These component tests supply no real-model A16 or production qualification credit.


Improve identifies the quality database in a plan by its canonical absolute path. Coordinator work identifies
that database by Ada Quality's durable UUID. Owner inspection checks the plan against the supplied database
path and independently resolves the opened read-only reporting session's UUID against the retained work.
These are distinct checks: a substituted path or a different durable identity refuses all owner witnesses.
The real owner fixture retains the actual producer UUID, covers both substitutions, and verifies unchanged
database bytes and modification times across successful and refused observations.
