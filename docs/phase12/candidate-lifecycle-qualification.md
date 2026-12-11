# Candidate lifecycle qualification

TASK-12A-10's owner implementation is committed as Quality Manager
`b647b9d0043164ba2f4b208874eb7cb0dc617ec8`. Its native programme receipt remains pending. This qualification covers
lifecycle persistence and its guards; it does not complete Phase 12 or authorize production activation.

Schema 3 appends the candidate and integration-recovery states, preserving existing enum ordinals and physical row
layout. Explicit writable upgrades from schemas 1 and 2 preserve installation identity, journal chunks and history.
Unknown legacy states or contracts fail. Candidate progress validates the current work generation, typed dispatch,
original registered-source identity and live project lease before atomically committing state, immutable evidence
and complete audit chunks. Generic writes cannot bypass those transitions. Conflicting concurrent writers retain
one immutable event; exact replay adopts it without another mutation.

Execution and integration reject expired requests before native calls. Future caller clocks cannot displace another
coordinator's live project lease. The native owner's exact execution replay supplies the retained invocation identity;
changing status audit references cannot substitute for it. AQ, original-native and integrated-native source fingerprints
have separate bindings. Final verification rejects task, revision, generation, policy or integrated-source drift before
starting assessment. Negative final verification enters explicit `Integration_Recovery`, granting no rollback authority.

| Check | Observed result |
| --- | --- |
| Final instrumented AUnit | 29/29 groups; zero failed assertions or errors |
| Complete production coverage | 10,474/11,626 lines, 90.09%; 123 sources, 39 required production objects, 49 compiled notes |
| Source/toolchain fingerprints | `197ee041b14eb104` / `7a5b142391f2b96c` |
| Required validation | `QUALITY_MANAGER_WARNINGS_AS_ERRORS=true alr build --validation -- -f`, exit 0 |
| Applicable journal flow | three termination checks, zero unproved; no flow errors/warnings |
| GNATdoc with warnings | exit 0; exactly the same 122 legacy warnings as qualified A05; zero new API warnings |
| Release checklist | exit 0, `Quality Manager release checklist passed` |
| Native adapter acceptance | 5/5 groups, separate from programme completion |
| Source audit | retained 15 complexity, two oversized and 30 broad-handler findings; zero long lines or new production findings |

The immutable reference codec is `candidate-evidence-v1`, with 23 required JSON fields. Unsupported versions,
duplicate/extra members, wrong types, malformed references, missing stage evidence and substitutions fail explicitly.
It reuses the existing length-framed SHA-256 journal blob codec. The original single-row attempt exceeded database
page capacity; immutable 256-byte chunks now commit in the same transaction as the pointer, work and event.

The component tests explicitly simulate independent qualification receipts. A11 protected-resource decisions and
A12's Native AND Freshness AND Scope AND Protection AND Target AND Regression AND Impact producer remain pending.
A13/A14 still own complete native authorization and source-domain orchestration. Existing legacy source comparisons
are conservative refusals, not evidence that the whole real coordinator pipeline is qualified. A read-only native
inspection confirmed the distinct fingerprint domains without running another model or integrating anything.
The genuine default-Qwen4 candidate and independent owner acceptance already qualified in A09 remain unchanged.

The artifact is retained privately in `obj/phase12-candidate-lifecycle-a10-20261211/`. All 894 cryptographic manifest
entries verify, including ignored compiler notes/counters, exact binaries, source context, documentation, reports and
auditor sources/binaries. The extracted source context exactly reproduces the measured fingerprint. It includes the
preserved private native working context needed for that whole-tree fingerprint; those runtime records were not
edited or committed by A10. The artifact is local and is not published.

Failed, exploratory and superseded checks remain separately identified and do not contribute to accepted coverage.
These include the initial row-size failure, a nested-object inventory mismatch, the 8 MiB-stack helper failure,
an empty archive from an incorrect null-data filter, and the synthetic-clock fixture corrected to exercise current
producer leases. The final auditor uses a 64 MiB tool stack and the complete production inventory. The historical
tracked coverage summary was restored after the release check. No threshold, gate or permission was reduced.

Alire pins GNAT 15.2.1; the actual GNATLS banner remains 15.2.0. The source audit retains baseline findings; its
maximum is 50 after expanding an already-complex release test. This is not a whole-repository source-quality pass.
This documentation commit records the separately qualified implementation revision and does not change its code.

| Artifact | SHA-256 |
| --- | --- |
| `source-context.tar` | `d1044f50ef09fa1c28d08e04a6000fc908139c4087fbab93d80245f6c0ad5926` |
| `observations.json` | `2c20ea3f0ab4a7c132200f80a441ca81dd5e8e60a1f125a4b0b7947b4afefd4c` |
| `coverage-audit/gcov-summary.txt` | `1e46b6a172fdf0a51461cafa20123b2f37b8e9ba01c1fe013bf4efc400ca5641` |
| `artifacts.sha256` | `1f0abb98d03987d64bd0a4e585235974408826af80ef15fd34779704827cb201` |
