# Candidate verification qualification

`TASK-12A-09` has a qualified owner contract in Improve commit
`4db56761ed76139368bb8f9857a24ec585d0f387`, branch `phase12-candidate-verification-20261211`.
The qualification checkout is `/tmp/phase12-candidate-verification-20261211/improve`; it is clean. Primary Improve
remains at `7305e50e9a05af62947e6d4487f7ee8b569fd6ee` to preserve the frozen baseline's physical reference.
Formal native programme completion remains pending; no production activation is claimed.

## Ownership and behavior

The operation loads the exact stored plan revision and authenticates its current registered source, exact baseline,
native publication origin, complete task definition and dependency-qualified contract through the existing Improve
authorization and publication APIs. It reads immutable measurements and the original request through the supported
AQ candidate reporting API. AQ owns candidate source hashing, selection, producer identity and freshness.

The shipped Model Runner framework GPR does not export its Candidates or Work units. Execution ownership is therefore
read through the bounded, declared `native-candidate-v1` CLI contract. No runner, task lifecycle or measurement engine
is duplicated. Required producers are AQ `7f33114fa88f7070176d912d85239744ad5b5f59` and Model Runner
`efe5dd86f706007d71b662d7fe6d2b61a6a32a5d`.

The distinct private preliminary report binds exact plan revision/content, task contract, native execution tuple,
candidate identity, manifest and original measurement request. Its length-framed SHA-256 also binds the complete
typed evidence, comparison policy and conclusion. Existing engine policy vetoes remain effective, including a new
critical regression outside the selected task. Review reproduced that omission before the fix; the regression test
now passes. Earlier passing gates on superseded source are retained as diagnostics, not accepted qualification.

The ordinary authoritative evaluator rejects candidate evidence. Preliminary evaluation writes no verification
history, changes no native task, integrates no workspace and publishes no registered-source quality result. Improve
storage schema 8 and existing CLI/JSON schemas are unchanged.

## Accepted owner gates

| Check | Observed result |
| --- | --- |
| Final authored-source fingerprint | `a7f978c90bbdbe26` |
| Changed production bodies, forced warnings as errors | pass, no diagnostics |
| Complete unchanged Phase 9 release gate | exit 0 |
| AUnit, normal and instrumented | 138/138 in each run, no failures or unexpected errors |
| Native runtime | schema, end-to-end, SIGINT, CLI black-box and external-model compatibility checks pass |
| Production coverage | 9,042/9,940 lines; owner reports 90.96% |
| Independent complete coverage audit | exact same counts, 167 sources, 56 required units, 85 notes and 85 counters |
| GNATdoc | exit 0, zero warnings; known package-renaming frontend diagnostic retained |
| Applicable proof/flow | 437 checks: 289 proved, 148 flow/termination, zero unproved |
| Source audit | baseline counts unchanged: 60 complexity findings, maximum 112, 68 broad handlers; zero oversized/long lines |
| Repository release checks | pass |

The full gate ran with genuine Fish 3.7.0 and Zsh 5.9. Its optional CLDR generator retains the existing missing-tarlib
limitation and leaves committed runtime data unchanged. A long temporary directory exposed the unchanged CLI
publication check's dependence on GNAT's 200-character exception-message bound; the same check and complete gate
pass with a short isolated temporary directory. No check, permission or quality threshold was changed.

Alire pins distribution 15.2.1 while GNAT tools identify as 15.2.0; applicable GNATprove identifies as 15.0. The
tracked historical coverage summary was restored after retaining the full qualified report and raw data, so generated
coverage is not committed. The source fingerprint is unchanged by that restoration. The owner gate regenerates
coverage before validating the source-bound report.

The separate clean pin-free publication gate remains **blocked**: the configured index lacks nine required SDK
releases. It is not claimed as passed, and no SDK release or deployment was published.

## Genuine default-model acceptance

An isolated registered project contained an intentional addition-for-multiplication defect. Its protected seven-case
AUnit suite initially had one pass, five assertion failures and one error. AQ measured the actual registered source;
Improve generated and stored the full nine-task plan, then published its exact failing-test task through the supported
approved publication route. The model could write only `src/calc.adb`.

The unchanged configured default Qwen4 model completed a bounded retry in native project `PROJECT-775C1C1FCC7716E4`,
task `TASK-001`, generation 2, workspace `WS-000002`, invocation `INV-000002`. Native independent build/test evidence
`VER-000001` passes. A separate copied-source Ada grader also passes all seven boundaries, including overflow.
The first attempt's invalid `verify` value was correctly refused by export and is retained with its native kept copy.

AQ completed candidate run 2 with all 33 indicators, preserving unrelated quality failures and exactly one registered
run. The original registered source remains failing. Native execution, export, measurement and preliminary report
replay preserve their exact identities. All 11 original authored files, 10 protected candidate authored files and six
generated configuration files remain unchanged.

| Binding | Exact value |
| --- | --- |
| Native candidate | `15ada1e9e6d8ca3de65e6dbd3ea7e3b7e021a7d45a3b2dc10f4e7454b45d200c` |
| AQ manifest | `925274cbc146accd3c0862f7997cc0c0ba4868d50d941bd2a28a4f1c31a91da6` |
| Original request SHA-256 | `9cefc906bfd3bf7ac7fc0d15c3a9dc54085e9ff7c9fe6e07fec1cdf28071e7ff` |
| Preliminary report | `preliminary-candidate-sha256-v1:12cabfa235022b145f6e7a6bccdd0939bb1fa0ca24f902b69c1e837de3f4c3f9` |

The final binary rejects nine substitutions: version, plan content, task contract, native task, generation, manifest,
request digest, registered run and inherited profile. Complete before/after manifests cover all four database/FTS
files and all 183 native files, including ignored runtime files; both manifests are byte-identical. Authoritative
verification history remains empty and the native task remains awaiting integration. A different launch environment
is correctly refused because the original execution-profile binding differs; no request was rewritten.

## Retained evidence

Ignored artifact root: `obj/phase12-candidate-verification-4db5676-20261211`.
Its complete 1,077-file manifest includes raw compiler notes/counters, independent reports, source archive, owner
gates, before/after manifests, qualification driver and native fixture evidence. Manifest construction explicitly
includes ignored files. Superseded counters and failed attempts are identified separately in `observations.json`.

| Artifact | SHA-256 |
| --- | --- |
| Observations | `6cd0b306cd9a0c0aa52fc78dd545acfedd48867243dd8d2c76e95c3c072dc229` |
| Complete evidence manifest | `f3747dd18b4b44932b0c79d6e10c1a9dcdb64b0bb8b103a303532af95627ac7b` |
| Qualified source archive | `ee00ac5b6eb5611c15661a3a642995fdfebae12ed4ed924982917e8a332a59f6` |
| Accepted complete gate log | `77f897e321e863eb82c9019754727034fa1db55d466e43856351a5c70585da87` |
| Accepted owner coverage summary | `3233786d9232d9b9748ab530d81e015bf21917e345a9afc773a4fcd451459c7d` |
| Independent detailed coverage summary | `a1ff19cc686e6ff1ff11fd2b2d36c2053383cb710f897d386b82877d252295fb` |
| Independent line inventory | `a591ef57a636ee0e1e060abe97233113937ae9534a78e827afc51cfca0b4722f` |

`TASK-12A-10` may now consume this exact qualified producer contract. The fixture task does not substitute for native
programme `TASK-012` completion, final registered-source verification, dependency qualification or activation approval.
