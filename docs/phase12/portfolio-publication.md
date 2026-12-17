# Verified publication and portfolio generations

The optional Ada integration project `tools/portfolio_sdk.gpr` links the
owner APIs. Its contract tests are in `tests/state_snapshot_contracts.gpr`.
The primary coordinator executable keeps its existing dependencies.

## TASK-12B-10

Use `QM_Backup_Inventory.Publication.Publish_Configured` with the same
inputs as [configured staging](backup-inventory.md). Supply a unique
leaf of 1 to 110 ASCII letters, digits, underscores or hyphens. Names
beginning with `pending-` are reserved. Keep the parent private, under
administrative control and protected against concurrent replacement.
`Publish_Portfolio` supports isolated owner fixtures without a physical
drive. It provides no volume qualification.

Collection creates `pending-LEAF`. The controller writes `manifest.v1`,
rereads it, checks the exact tree, and syncs files and directories from
the leaves up. A Linux `renameat2` with `RENAME_NOREPLACE` publishes
the directory on the same filesystem. The parent is then synced.
Existing points and abandoned staging directories block name reuse.
Failed staging never qualifies. A failure after staging can leave a
private pending tree for investigation. If the final parent sync fails,
`Durability_Unknown` carries the digest for reconciliation. Never infer
durability from the visible name alone.

Keep the returned SHA-256 separately in trusted coordinator evidence.
`Verify` requires that digest and the final leaf name, checks the
version and owner schemas, and compares all file bytes, lengths, file
modes and directory membership. Directory modes in the manifest record
the original permissions for restoration. Staging uses local directory
permissions inside the private root. Checksums do not authenticate a
replacement digest supplied by an untrusted source.

Each frame consists of an unsigned decimal byte length without leading
zeroes, a colon and that many bytes. The sequence starts with
`qm-backup-v1` and the final leaf. It includes the three ordered database
descriptors, workflow count and descriptors, verified export count, total
bytes and member count. Descriptors contain identity, snapshot, schema
and generation. Members follow in bytewise path order and contain path,
role, directory flag, mode, size and digest. Scalar payloads use Ada
`'Image`. Re-encoding must reproduce the manifest exactly. The manifest
is bounded to 32 MiB. The collector's normal limits still apply.

## TASK-12C-02

`Quality_Manager.Storage.Portfolio.Capture` holds the assessment database
for the expected persistent identity and reads all nonremoved projects
in registry order, including disabled ones. It collects each production
manifest and caller-selected test, build and tool subcrates in supplied
order. Keep that order stable for exact replay. Every crate is inspected
again before storage. Unavailable evidence prevents a write.

A vertex binds the assessment UUID, project ID, canonical project path,
manifest root, crate, scope, source identity and lock and manifest hashes.
Its adjacency list preserves Ada Quality's direct flag, scope, version
constraint, resolved version, origin, location, source identity, Git
repository and commit. Direct rows represent dependency edges. Indirect
rows represent reachable dependencies without inventing their immediate
parent. Match local targets by canonical path and exact source identity.
A Git working tree remains mutable even with a pinned commit. An archive
uses the immutable digest from the solver. Names alone cannot join nodes.

Each generation has a coordinator identity, assessment identity and
snapshot. The `portfolio-graph-v1` format embeds the upstream contract
and uses the same byte framing. A single coordinator transaction writes
an immutable metadata record and digest-bound chunks. The first generation
is one. A gap or a conflicting replay fails. Identical replay returns the
existing value. Generic writes cannot change these keys. `Read` verifies
the generation, owner bindings, payload and canonical encoding. It returns
historical evidence even if live files have changed. Recheck mutable
sources before using those records for current decisions.

Limits are 256 vertices and 1 MiB per encoded generation. This work does
not schedule publication, prune history, restore data, compute downstream
impact or authorize production activation.
