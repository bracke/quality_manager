# Coordinated backup inventory

TASK-12B-09 lives in `QM_Backup_Inventory` in the native integration source
directory. Its output is a private working directory and an in-memory
inventory. Publication, scheduling and restoration are separate tasks.
A staging directory alone cannot serve as a recovery point.

## Configured collection

Call `Stage_Configured` with the production JSON path, expected deployment
identity, independent UUID file path, a fresh leaf name and the three
expected database paths and persistent identities. The file containing
the backup filesystem UUID must contain the 36-character UUID followed
by one LF. Protect both configuration files independently of the drive.
Use a trusted Model Runner executable for the read-only export checks.

On Linux the backup directory must already exist as a private, canonical
directory directly inside a dedicated mount. The adapter compares both
the mount and directory UUIDs with the pin via `findmnt`. It checks the
directory identity before creation, requires a new private child on that
volume and rejects input files on the backup volume. It never creates a
missing mount or a missing parent. Use an administrator-controlled parent
that other users cannot rename or replace during collection. Path checks
cannot exclude hostile concurrent changes to the mount or its ancestors.

The configuration, drive pin, quality policy and Improve configuration
are staged in that order. Their logical names are `CONFIGURATION/1`,
`CONFIGURATION/2`, `POLICY/3` and `CONFIGURATION/4`. The unpinned
`Stage_Portfolio` primitive supports isolated tests. The lower-level
`Collect` callback accepts an independently supplied list of projects and
requires all four external roles, including Git and candidate evidence.

## Source closure

* Retain coordinator schema 3, assessment schema 8 and Improve schema 8
  holds. Summary uses the held assessment snapshot. Enumerate one to 64
  nonremoved registrations in registry order, including disabled projects.
  Acquire all native schema 1 holds and retain them through both scans.
* Compare native identities with saved onboarding records where present.
  Scan active and retired coordinator candidate references, qualifications,
  integration and applicable recovery contexts. Match native export intents
  and outcomes to export directories. Validate each through
  `work candidate-status` and check execution identities against coordinator
  references. An empty history requires successful owner scans. The inventory
  distinguishes zero verified exports from an unchecked manual collection.
* Copy the native workflow trees, including candidate bytes and result
  records, to `workflows/N`. Copy Git HEAD, refs, objects and available
  packed refs, index, logs and worktree metadata to `git/N`. Check the
  staged HEAD commit and run strict full Git fsck. This supports ordinary
  SHA-1 repositories with local object storage. Shallow repositories,
  alternate object databases, linked project roots and grafts are refused.
  Hooks, local Git configuration and uncommitted source files outside
  native state are outside this inventory.
* Enforce item, depth and byte limits. Record source modes, SHA-256 and
  lengths. Check copied file bytes and modes and repeat the source scan.
  On exceptions, release all holds and attempt cleanup only for the new
  staging directory with its original filesystem identity. The two scans
  detect persistent drift. Only cooperating owner writers are excluded.

## Verification

On 17 December 2026 the five AUnit groups in
`tests/state_snapshot_contracts.gpr` passed under GNAT 15.2.1 with strict
warnings at `-O1`, normally and with atomic GCOV counters. The portfolio
fixture uses an actual Git commit and disabled registration. It checks
copied digests, refuses an empty portfolio, an existing destination, an
orphan export, Git alternates, a missing branch and a coordinator reference
to a missing native workspace. Prior staged bytes survive all refusals.

Additional isolated runs used a copy of the A14 bridge owner fixture
with export `5d773136eb76f4d4dd277535e193479e5e2f041beb1bb2d6efe907aeacf1a8aa`.
The actual Model Runner CLI validated the export. Scratch variants of
the test used simulated coordinator references for TASK-001, generation 1,
WS-000001 and INV-000001 before and after the export transition. The local
observe configuration loaded and staging refused an unavailable volume.
These extra runs depend on local inputs outside the permanent AUnit suite.

Combined focused coverage was 295/308 body lines, 126/140 evidence subunit
lines and 3/3 specification lines (424/451, 94.01%). A separate full production
scan covered 16,369 of 17,672 executable lines in 64 units at -O1.
The coordinator suite passed 47/47, storage 4/4, workflow 3/3 and
cross-owner snapshots 5/5. The release checklist and controller coverage
format check passed. The journal was analyzed in an isolated proof
project with zero checks generated. GNATdoc rendered the inventory API
separately after the combined project reported dependency diagnostics.

The workflow and candidate checks use scripted fixtures. A successful
write to the pinned physical drive is outside this isolated run. The
results grant no production, remediation or activation credit.
