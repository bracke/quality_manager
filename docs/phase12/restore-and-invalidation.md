# Restore rehearsals and dependency evidence

## TASK-12B-12

Use `QM_Backup_Inventory.Publication.Restoration.Configured` for a deployment.
Supply the deployment configuration, a separately retained volume UUID pin,
the recovery point name and its trusted manifest SHA-256, original owner
bindings and project identities in registry order. Select a fresh leaf in
a private, exclusive staging directory outside the backup volume and all
live project and database trees. Keep the staging area under one operator's
control throughout. The isolated `Stage` API omits deployment and volume
checks for disposable fixtures.

The manifest retains its original names. The staged inventory maps each
workflow and Git repository to `projects/N/.model_runner` and
`projects/N/.git`. Configuration, policy and database members keep their
relative names. Verification reopens the staged owners, checks the registry,
plan, work and candidate references and runs strict Git checks. The runner
must come from the trusted installation. No executable comes from the backup.

A successful rename exposes only the verified rehearsal. A sync failure
after rename raises `Durability_Unknown`. Preserve the destination and use
`Recheck` with the original point name and digest to reconcile it. A
pre-existing pending tree blocks a retry and requires separate inspection.
No code here replaces live databases, checks out a worktree or grants
permission to activate. Recheck under exclusive control immediately before
any separately authorized recovery operation.

## TASK-12C-04

Use `Quality_Manager.Storage.Portfolio.Algorithms.Invalidation.Bind` at
observation time with the latest persisted graph generation, the registry
identity, the consumer's `Key` and its independent Impact witness. Keep the
private receipt alongside that exact witness. Missing receipts require
fresh qualification. Never recreate a lost receipt from a later graph.

Call `Revalidate` before using that witness. It checks every generation from
the observation through the supplied head, including intermediate changes
that were reverted. It reopens live evidence for the consumer and reachable
registered inputs. An immutable archive is identified by its recorded
resolution and digest. An unrelated local checkout is outside that closure.
Missing evidence, a stale head, a substituted witness or a history longer
than 64 generations requires fresh evidence. Ordinary subject, policy,
expiry and authorization checks still apply. The adapter only downgrades
evidence and leaves historical graphs unchanged. Receipts are in memory.
No storage migration or change to runtime activation is involved.

Both APIs are part of `tools/portfolio_sdk.gpr`. The real database,
registry, local Git and dependency fixtures run in
`tests/state_snapshot_contracts.gpr`.
