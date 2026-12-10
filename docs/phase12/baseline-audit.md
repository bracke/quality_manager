# Phase 12 implementation baseline audit

Task: TASK-1200-03 (phase12_baseline_audit). Requirements: REQ-P12-001, REQ-P12-002, REQ-P12-017, REQ-P12-018.
Audit basis: `docs/phase12/baseline.md` (frozen snapshot of 10 December 2026, bound by `baseline-proof.json` and
`baseline-evidence.sha256`). Producer qualification is already complete; this document publishes the audit only.

## Frozen producer snapshot

The following table is copied unchanged from the frozen qualified source snapshot in `docs/phase12/baseline.md`.
The inventory includes the exact proof, so another set of producer revisions cannot reuse these receipts.

| Producer | Exact revision | Passing AUnit cases | Production lines covered |
| --- | --- | ---: | ---: |
| quality_manager | 8a2cad60f8cfe7661b610d77c701934e83fcf273 | 27 | 9,079/10,078 (90.09%) |
| ada_quality | 444db18801f22ac7f36df6340e16eb6fd7cb3a29 | 61 | 12,386/13,616 (90.96%) |
| ada_quality_summary | acccaf10fc7d15d7db9af4abf4dad64dab7bbbbd | 75 | 3,347/3,464 (96.62%) |
| improve | 7305e50e9a05af62947e6d4487f7ee8b569fd6ee | 135 | 8,794/9,630 (91.31%) |
| model_runner | 53bc1c678a75b8194ad5ba62d9d8f2c12f0b8363 | 1,223 | 151,770/168,597 (90.02%) |

All five producer revisions are committed owner revisions; every producer passes its complete exact-source
production coverage at or above 90% (REQ-P12-018). The native execution/verification ID for the qualified
Model Runner aggregate is VER-000011.

## Model Runner qualification

Model Runner's complete native aggregate passes in VER-000011 and remains current after store reopening. Its
separate default-Qwen4 headless run, independent seven-boundary grader, protected-file checks and exact replay
also pass. These results are part of the retained frozen qualification for model_runner revision
53bc1c678a75b8194ad5ba62d9d8f2c12f0b8363.

## Retained-counter limitations

Coverage retains earlier successful counters only for byte-identical complete compiler notes; all data for
rebuilt notes is fresh. This is not a claim that every retained coverage process ran again on 10 December.
Improve's coverage driver removes scratch counters after publishing the source-bound report; raw Improve
counters are not claimed as retained. These limitations are retained here as stated in the baseline.

## Retained qualification limitations

- Improve's unchanged full Phase 9 gate passes with genuine private Fish 3.7.0 and Zsh 5.9 installations, with
  strict builds, 135 AUnit cases, CLI publication fault injection, optional model runtime integration, GNATdoc,
  GNATprove, complete coverage and release checks; its proof reports 289 proved checks and zero unproved checks.
- Existing documentation frontend limitations for quality_manager and model_runner remain recorded in their
  owner logs; the successful exit statuses do not imply those frontend limitations disappeared.
- The first exact Ada Quality root validation command fails because its current root Alire resolution cannot find
  seven declared GPR dependencies; no source was changed to conceal that failure.
- ada_quality_summary's root validation build completed, but dependency warnings show that --validation alone
  is not proof every project applied -gnatwe.
- The native project-level receipt profile is `phase12_baseline_frozen`. It supplies no completion waiver,
  changes no implementation-task profile or permission, and leaves TASK-1200-03's seven completion gates intact.
- Formal programme completion remains pending until its actual work is captured and accepted through the native
  workflow. The qualified assessment-preparation branch is subsequent work, outside this frozen baseline.

## No production activation

This audit records the qualified implementation baseline only. It performs no production activation: no
unauthorized production activation, no private native records, no weakened gates, and no unapproved destructive
recovery. Sensitive modifications, integrations, external notifications and activation retain their explicit
policy/operator gates. The harness independently verifies the frozen producer receipts afterwards; this document
edits no proof, inventory, gates, tests or native state.
