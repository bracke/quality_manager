# Protected resource qualification

TASK-12A-11's owner implementation is committed as Quality Manager
`31c20bd62f7a7dbfdc3e618d73705030bb8cfad7`. Its native programme receipt remains pending. The implementation and
trusted-input boundary are described in [protected resource decisions](protected-resource-decisions.md).

The evaluator detects complete-inventory additions, removals and byte/size/executable changes. Protected resources
retain separate, overlapping actions; unknown semantics require explicit review. Each required action needs its
own exact durable operator approval, bound to candidate/native execution, original source, both inventories,
project, plan/revision/task/content and effective policy. Publication authority cannot substitute. Revocation,
exclusive expiry, future/anonymous grants and backdated caller clocks fail closed. Policy intersection cannot
expand the fixed maximum or override denial. The maximum policy identity advances to version 2; enum additions
preserve old positions, and coordinator schema 3 and the existing approval JSON contract remain unchanged.

| Check | Observed result |
| --- | --- |
| Final fresh instrumented AUnit | 30/30 groups; zero failed assertions or errors |
| Native adapter regression | 5/5 groups; zero failures or errors |
| Complete production coverage | 10,722/11,871 lines, 90.32%; 125 sources, 40 required production objects, 50 compiled notes |
| Protection component coverage | 238/242 lines, 98.35% |
| Source/toolchain fingerprints | `415f054ab6e97536` / `7a5b142391f2b96c` |
| Required forced strict validation | `QUALITY_MANAGER_WARNINGS_AS_ERRORS=true alr build --validation -- -f`, exit 0 |
| Applicable journal flow | three termination checks, zero unproved; no flow errors/warnings |
| GNATdoc with warnings | exactly the same 122 legacy warnings as A10; zero new API warnings |
| Independent source audit | exactly the same findings as A10; no new findings or long lines |
| Release checklist | exit 0, `Quality Manager release checklist passed` |

Tests cover deletion, coverage and policy controls, overlapping permissions, executable changes, unsupported and
malformed inventories, source/generation substitution, wrong-action/project/revision/content/policy grants,
expiry boundaries, revocation, deterministic replay and reopening the durable store. Decisions change no source,
policy, approval, history or native state. Component fixtures explicitly simulate independent owner evidence.

The retained private artifact is `obj/phase12-protected-resources-a11-20261211/`; all 451 cryptographic manifest
entries verify, including ignored raw compiler notes/counters, final reports, test binaries, strict-build binary,
source context and auditor sources/binaries. The extracted context reproduces the exact source fingerprint.
It privately includes preserved native working context needed for that fingerprint; those records were neither
edited nor committed. Failed and superseded checks are identified separately and excluded from accepted coverage.
The tracked historical coverage summary was restored after the release check. No gate or threshold was reduced.

This read-only evaluator is not an integration capability. Trusted adapters must independently establish inventory
completeness. The eventual consumer must recheck current work/source/policy, revocation, expiry and fenced ownership;
separate approval reads do not promise a transactional revocation snapshot. A12's complete qualification predicate
and A13/A14's native guard and source adapters remain pending. No new model run, real candidate integration,
production activation or publication occurred. The actual GNATLS banner remains 15.2.0 despite Alire's 15.2.1 pin.

| Artifact | SHA-256 |
| --- | --- |
| `source-context.tar` | `7297fa97c4f16d24bad0a6822e5d45e21dca0db1c42b58400c8f4a3fbffc63ee` |
| `observations.json` | `8d002d35127290229f4f48597e047c9ae717995c1301edce2debd270844ec6fe` |
| `coverage-audit/gcov-summary.txt` | `b132dcc044a7b3ad32db424a33b3e30a9497ed26e90889b9324ffd9a7a99c037` |
| `artifacts.sha256` | `0a2288e931831b3b3c312e3334fd94609ba17415d6349901c79e4a9518bcf33a` |
