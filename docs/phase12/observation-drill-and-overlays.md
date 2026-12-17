# Observation recovery and dependency overlays

## TASK-12B-13

The recovery test in `tests/state_snapshot_contracts.gpr` uses the shipped
observation configuration with a fresh deployment root. Run the AUnit
binary from the Quality Manager root with a qualified sibling
`../ada_quality/bin/ada-quality` and the selected GNAT toolchain available.
Phase 12 builds and tests use the Model Runner isolation launcher.

The test initializes empty coordinator, assessment, improvement and native
stores, creates a local Git history, and registers one eligible project.
It checks both observation mode ceilings and uses the real discovery CLI.
The Ada Quality operation API derives the request. The coordinator persists
the exact encoded request before execution and reconciles the result before
backup. An immediate second schedule tick must stay idle.

The test restores into an empty private leaf. It reopens the restored
coordinator and assessment stores, decodes the retained binding, checks
the operation digest and replays the original request with the restored
policy. The run ID, ownership fence and digest must match. A separate
reporting session must see exactly one run. The adjacent staging tests
cover wrong identities, incomplete trees, collisions and preservation
of unrelated files.

This is a non-operational drill. It exercises the isolated portfolio
scheduler and restore APIs, with no candidate exports in the fixture.
It does not install a service, mount a drive, time a production recovery,
or replace a live database. The operator drill in
[disaster recovery](../disaster-recovery-drill.md) remains separate.

## TASK-12C-05

`Quality_Manager.Storage.Portfolio.Overlays` consumes the Ada Quality
dependency inventory, workspace and immutable candidate APIs. Supply a
current consumer inventory, the selected crate, its original source
identity, the expected native candidate ID and the independently resolved
candidate view. Use `Path` only after successful `Prepare`. Call `Verify`
before consuming the staged result and `Cleanup` when done.

This adapter supports relative local sibling pins with unchanged dependency
manifests. It preserves the consumer manifest and lock, verifies the private
resolution and replaces only the selected private copy. Archive pins stay
unchanged. Git checkouts, absolute pins, other layouts and changed candidate
manifests require separate resolution support and are refused. No registered
file is rewritten. This API does not execute candidate code or approve a
candidate.

The owner test in `tools/owner_candidate_checks_tests.gpr` uses the
existing scripted native agent with a real export. It compares staged
source with the replacement, rejects substitutions and drift, damages
the disposable overlay to test revalidation, and verifies cleanup and
the original registered input. AUnit also checks missing candidate evidence.

The producer contracts are Ada Quality `9f343b36`, Improve `cfef2a36`,
Model Runner `3d7b4d35` and Ada Quality Summary `4efbd49f`. No producer
schema or activation authority changes.
