# Phase 12 implementation baseline

Inspection date: 3 December 2026. Revisions identify local source, not a claim about GitHub HEAD. Worktrees were clean
at inspection after committing the validated targeted review corrections as quality_manager 6134fed. Phase 12
programme/documentation commits will be recorded separately and do not retroactively change this implementation baseline.

| Component | Exact revision | Executable-reported version | Persistent format |
| --- | --- | --- | --- |
| quality_manager | 6134fed8a975c4d06b36f967de884eb44487320f | 0.1.0-dev | coordinator schema 1; qualification attempt/operation 4; local checks 3; evidence 2 |
| ada_quality | d7d9cfb272838e34b6c1e6923ca593281cd72378 | 0.1.0 | assessment database schema 6 |
| improve | 629f81040a1c1671d99dea530688e7af5fecb0b4 | 0.1.0 | remediation schema 8; JSON envelope 2 |
| model_runner | f88d6ffed848ca26234405ff7dec1c68757bbdda | 0.1.0-dev | model_runner-framework state version 1; per-record schemas; headless work schema 1 |
| ada_quality_summary | d342411b9d1f4c7ad708cff975e32c5b64f0e982 | 0.1.0 | read-only Ada Quality schema 6; report envelope 1 |

Version probes identify the binaries inspected; until rebuilt they do not prove which commit produced a binary.
Model Runner native formats have per-record schema/version headers, not a second assessment database schema.
Its current capability response advertises inspect/execute/status/cancel/recover/integrate, noninteractive execution,
idempotent operations, exact lookup and isolated workspaces, with semantic conflict resolution disabled.
The device probe reports llvmpipe software rendering; it is not evidence that a production GPU workload is available.

All roots select gnat_native =15.2.1. The installed GNATLS/gcov report 15.2.0. Supporting source/pin identities must
be retained with each verification record; root manifests differ in whether dependencies are immutable Git pins or
mutable sibling path pins. Quality Manager's exact immutable library pins are in .github/dependency-lock.txt.

## Existing functionality to preserve

| Requirement area | Existing implementation | Phase 12 distinction |
| --- | --- | --- |
| Orchestration | maintenance, campaigns, release qualification, bounded scheduling/retries, authorization, append-only journals and fenced leases | extend, do not replace |
| Assessments | authoritative engine, schema-6 identity, registered-source reports, coordinator journals | producer-side operation identity and automatic interrupted-response recovery missing |
| Native execution | Framework.Work, native tasks/workspaces, headless work-v1 replay/lookup | immutable candidate export and independent qualified integration contract missing |
| Independent verification | exact Improve plan/task revision, authoritative registered-source assessment, regression evidence | pre-integration candidate scope and preliminary verification missing |
| Release safety | private owned checkouts, exact committed source, complete workspace additions, bounded inventories, structured proof, authorized attempts, resolved audit lineage | retain; not equivalent to Phase 12 candidate qualification |
| Long operations | whole-release heartbeat/fencing and serialized store access in 6134fed | retain and test new paths against the same ownership epoch |
| Deployment/reporting | existing systemd units, CLI status/history/doctor, signed evidence/SBOM, recovery documentation | planned deployment/onboarding/backup/resource/supervisor APIs remain missing |
| Portfolio | qualified project identity and campaigns | source-qualified dependency graph/overlays/downstream qualification missing |
| Telemetry | durable attempts and native outcome records | verified strategy scoring and actual adaptive production comparison missing |
| Production evidence | earlier source/fixture/selected live exercises documented in legacy records | no Phase 12 5-project/30-remediation/7-day qualification evidence established |

## Baseline verification status

TASK-1200-03 is in progress. Actual commands and failures belong in implementation-status.md and native verification
records. Historical coverage/release reports are labelled historical rather than substituted for fresh evidence.
The committed coordinator correction was validated with 27/27 AUnit cases, 9,079/10,078 production lines (90.09%),
a forced warnings-as-errors build, Journal GNATprove, GNATdoc and static checklist on 2 December. This is prior evidence.

The first exact Ada Quality root validation command fails because its current root Alire resolution cannot find
seven declared GPR dependencies. No source was changed to conceal that failure. Summary's root validation build
completed, but dependency warnings show that --validation alone is not proof every project applied -gnatwe.
