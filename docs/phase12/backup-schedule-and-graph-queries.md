# Backup scheduling and dependency queries

## TASK-12B-11

`QM_Backup_Inventory.Publication.Schedule` adds a clock-driven operation
to the [publication API](portfolio-publication.md). Build the optional
one-shot command with `alr exec -- gprbuild -P tools/backup_schedule.gpr`
in the qualified portfolio SDK environment.

```text
backup_schedule preview CONFIG DEPLOYMENT UUID_FILE COORDINATOR_ID ASSESSMENT_ID IMPROVEMENT_ID PROTECTED_SHA256_OR_DASH
backup_schedule tick CONFIG DEPLOYMENT UUID_FILE COORDINATOR_ID ASSESSMENT_ID IMPROVEMENT_ID PROTECTED_SHA256_OR_DASH
backup_schedule prune CONFIG DEPLOYMENT UUID_FILE COORDINATOR_ID ASSESSMENT_ID IMPROVEMENT_ID PROTECTED_SHA256_OR_DASH TOKEN
```

Supply absolute canonical paths, the operator-selected deployment,
the independent filesystem UUID pin and the three durable owner IDs.
The private coordinator state directory holds `backup-schedule.v1` on
a separate filesystem from the backup parent. Both directories must
already exist. The production configuration supplies the interval and
retention count. Configuration does not grant activation authority.

After separate deployment approval, arrange for a host timer to invoke
`tick` at least once per configured interval. The command uses Unix time.
The first tick is due immediately. Subsequent ticks compare the last
committed publication time with the interval. A missed window produces
one fresh point. No timer is installed by building this tool.
Clock rollback, concurrent ownership, unavailable volumes, missing
evidence and damaged history cause refusal.

`preview` makes no filesystem changes. If retention is exceeded it
identifies one old eligible point and returns an approval token. Use
`prune` only after reviewing that point. The token binds the journal,
interval, count, protected digest and victim. A successful prune consumes
the plan. Repeat preview for further retirements. The token identifies
the plan and is not an operator credential. Pass the independently
validated restore digest on every operation when such a point exists.
Use a dash only when no additional point needs protection.

The newest configured number of points always survives. The selected
victim and newest point must both pass full verification with their
independent recorded hashes and expected owner identities. The scheduler
never selects unrelated directories or pending trees. A failed
verification stops deletion. The host must prevent unrelated writers,
mount changes and replacement of private paths during an invocation.

An exclusive process lease protects a bounded 32 MiB journal. Records
use canonical frames with a SHA-256 chain bound to the deployment,
paths and owner identities. Keep the journal protected independently.
A tick persists intent before collection and the validated manifest
digest before publication. A later tick can adopt the exact sealed
point, finish its rename, or cancel an attempt that left no files.
A prune first records intent, then moves the verified victim out of the
published namespace with a no-replace rename. On restart a complete
retiring tree is restored or a completed deletion is recorded. Partial
or ambiguous trees and torn records require manual investigation.
Do not reset or truncate the journal to bypass a refusal.

## TASK-12C-03

`Quality_Manager.Storage.Portfolio.Algorithms.Analyze` takes a qualified
graph generation. Use `Key` for a registered vertex and `Target` for a
resolved edge. Keys distinguish project identity, manifest path and
scope. Local links and detached checkouts join registered production
roots only on matching canonical path, crate and exact source identity.
External endpoints retain their resolved identity. A mismatched source
is refused. Historical analysis does not read current files.

`Lookup` selects direct or transitive edges in either direction.
Downstream lookup reverses the relation. Solver-reported indirect rows
contribute to reachability without becoming direct edges. Closure excludes
the starting vertex. `Components` returns mutually reachable groups in
dependency-first topological order, with stable key ordering for ties.
The traversal is iterative. A strict dependency reaches fewer vertices
than its consumer after grouping cycles.

`Fingerprint` hashes the root and sorted reachable node evidence. Node
evidence includes the scoped, sorted dependency declarations and exact
source and manifest identities. Reordering equivalent input leaves
fingerprints unchanged. `Compare` reports added and removed identities,
locally changed evidence, and surviving nodes with changed closures.
Comparisons across coordinator or registry identities are refused.

The hard limits are 256 registered manifests, 512 total endpoints,
8,192 resolution rows and 8,000,000 traversal steps. Callers may lower
the latter three limits. Exhaustion raises `Unavailable` without returning
a partial analysis. Changes are observations only. Evidence invalidation
and authorization decisions belong to later tasks.
