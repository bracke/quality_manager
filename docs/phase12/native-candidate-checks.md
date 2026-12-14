# Native candidate verification adapter

`Integrations.Runner.Candidate_Checks` resolves Model Runner's independent workspace-verification receipt through
an explicitly configured trusted SDK executable. It grants no integration authority and supplies only the Native
qualification obligation. Freshness, scope, protection, target, regression and downstream impact remain separate.

The operator configures `Candidate_Evidence_Executable` on the existing runner adapter. An empty setting refuses
inspection before invocation. The executable is trusted configuration, not a path accepted from model output.
Build `tools/native_candidate_checks.gpr` in the qualified Model Runner Alire dependency environment, with that
owner's project on `GPR_PROJECT_PATH`. The helper requires the public candidate-verification SDK contract; it does
not inspect private native files or accept caller-written assertions of verification success.

The helper takes exact project, candidate, verification and execution-operation identities. It opens the native
store under its supported exclusive lifecycle, reads and rehashes the sealed candidate, inspects the exact current
verification, and reads the immutable headless operation before and after inspection. It stages no transaction.
Ordinary store opening can refresh operational lock metadata or recover previous owner work. If opening reports
recovery changes, this invocation refuses to emit a candidate-check receipt; it is not advertised as a side-effect
free store opener. The SDK's independent inspector itself retains its no-record-write contract.

The coordinator validates both closed version-one envelopes, the complete receipt SHA-256, native project/task/
generation/workspace/invocation identities, exact verification, bounded log identities and hashes, and the original
operation outcome. The latter must match the frozen task revision, original native source, execution policy,
operation, generation and workspace, and still describe work awaiting integration. Registered-source verification
is never inferred from this workspace receipt.

Only successful inspection constructs the private report; no public JSON decoder can construct it. Its Native
witness binds the complete coordinator candidate subject, frozen qualification policy and complete owner envelope.
The observation uses the coordinator's actual clock, with a window of at most 300 seconds. A slow, failed,
missing, malformed, incompatible or substituted response leaves the payload and every witness field empty. The
complete envelope is available for immutable retention and later independent revalidation; its digest alone is
not authority. Existing storage and native integration consumers must still recheck all seven gates and the fence.

The adapter passes the same PATH-only environment as native execution. Verification recorded under another
environment correctly refuses; callers must preserve the execution environment rather than waive its freshness.

## Validation scope

The new AUnit group uses an explicitly simulated transport to cover successful decoding, exact replay, identity
substitution, malformed receipts, failed process exits, missing configuration, bounded validity and expiry. It
also checks that a successful Native observation cannot satisfy the complete seven-gate predicate.

`tools/native_candidate_checks_tests.gpr` exercises the actual native candidate and verification APIs and the
production helper. Run its executable with only PATH in its environment, matching production dispatch, and pass
the helper's absolute path. Its independent `test -f` check is an actual native process. The coding agent, headless
operation journal and AQ/Improve references are explicitly simulated in a disposable component fixture. Replay,
missing verification/operation, changed active/sealed bytes and changed environment are checked against complete
primary native-record snapshots. These tests are component evidence, not a real-model remediation or A16 closure.

## Owner qualification

The forced strict root build and strict test build pass. Complete normal and fresh atomic instrumented suites
each pass all 36 groups with no failed assertions or unexpected errors. Actual native SDK interoperability and
the five programme-adapter acceptance groups pass. The original initializer's subprogram-pointer profile remains
usable, and a recovery evidence executable cannot silently become a candidate verification producer.

The independent Ada audit includes all 180 production sources, 50 required production objects and 70 current
compiler records. It covers 13,735 of 15,163 emitted executable lines (90.58%). Independent per-file and emitted-line
sums reproduce those totals. Compiler notes and executable binding records were frozen before execution. The
68 matching counter records come only from the successful complete atomic suite and owner acceptance parents;
earlier failed setup and interoperability attempts contribute no counters.

All three applicable journal termination checks are discharged. Public documentation retains exactly the existing
122 warnings, with no additions. The source audit retains its exact existing findings: maximum complexity 50,
15 complexity findings, two oversized files, zero long lines and 30 broad handlers. No waiver or threshold changes.
The independent release checker passes with the fresh complete coverage envelope; the historical tracked coverage
file is restored byte for byte afterward.

This qualifies the Native adapter component. The six other independent owner gates, real-model safety scenarios
and complete A16 qualification remain open. No production project/remediation counts, scheduled operating days,
integration, recovery or production activation are established by this adapter.
