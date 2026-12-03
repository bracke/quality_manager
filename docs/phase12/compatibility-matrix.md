# Phase 12 compatibility matrix

The exact five source revisions are in baseline.md. This matrix records compatibility evidence, not merely names
that resemble proposed contracts. A dirty worktree or successful version probe is not a released contract.

| Producer | Current consumer compatibility | Proposed Phase 12 additions | Gate |
| --- | --- | --- | --- |
| AQ d7d9cfb272838e34b6c1e6923ca593281cd72378 | legacy registered-source CLI/Reporting, schema 6 | assessment operation, candidate scope, dependencies, snapshots | blocked until producer acceptance/commit |
| IMP 629f81040a1c1671d99dea530688e7af5fecb0b4 | exact plan/content/revision, JSON v2, storage 8 | preliminary candidate verification, snapshots | blocked until producer acceptance/commit |
| MR f88d6ffed848ca26234405ff7dec1c68757bbdda | native Framework API and headless work-v1 capabilities probed | candidate export, qualified integration, resources, telemetry, snapshots | proposed, not available |
| AQS d342411b9d1f4c7ad708cff975e32c5b64f0e982 | registered-source Reporting/read-only JSON v1 | explicit candidate isolation against changed AQ scope | depends on committed AQ change |
| QM 6134fed8a975c4d06b36f967de884eb44487320f | legacy integrations and hardened release contract 4 | guarded candidate orchestration and Phase 12 operations | not implemented |

## Verification receipt for each new producer contract

Each future row must name contract ID/version, owner repository, clean committed revision, migration range,
positive/negative/replay/concurrency tests, native verification ID and evidence digest, and the consuming revision.
Until those fields exist and resolve, dependent mutation is unavailable. Existing public APIs remain supported or
receive an explicit versioned extension; no caller may construct private records.

The programme's proposed package/CLI names and numeric operating thresholds are not advertised as available merely
because they occur in this documentation. Threshold approval is pending the operator's contract-freeze response.
