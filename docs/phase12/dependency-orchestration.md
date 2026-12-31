# Dependency orchestration qualification

TASK-12C-09 combines the eight dependency contracts. Run the tests on
disposable registries and project copies inside Model Runner's
`tools/phase12/bin/phase12_run`. Build the CLI and its adjacent `qm_dependencies`
helper before running the state snapshot contracts.

## Graph and restart

The orchestration case in `tests/state_snapshot_contracts.gpr` registers
alpha and beta with local pins to each other. A third project depends
on alpha. The two-node component precedes the client. A change to beta
requires checking alpha and the client. The scheduler reserves all three
projects exactly once.

Redirecting the client's pin to a missing path or to beta must fail
without publishing a new generation. After restoring the pin and
reopening storage, the first capture must replay exactly. Editing beta's
source then affects all three projects and preserves the earlier graph.

## Candidate and competing worker

The owner fixture in `tools/owner_candidate_checks_tests.gpr` uses Improve,
a scripted Model Runner candidate and an Ada Quality assessment. Quality
Manager checks both mandatory consumers against private overlays. The
second consumer applies a fixture policy that rejects any growth in
dependency source bytes. This policy detects the whitespace change. It
does not measure performance.

In a separate attempt a competing Ada task releases and reacquires the
reservation under the same owner name during the second callback. Even
two successful observations cannot supply impact evidence under the old
lease generation. After reopening storage, the new holder can finish.
The receipt survives another restart. Release, reacquisition and graph
supersession cannot revive stale evidence. Ada Quality Summary checks
the registered project path, snapshot identity and baseline run before
the exercise, after takeover and after qualification.

The suite also refuses missing, failed, foreign, unsupported, duplicate
and expired observations. The other qualification gates use fixtures.
No test authorizes production integration.

## Measurement

Measure Quality Manager's current production closure. Recheck Ada Quality
against its 12C-01 proof. Reuse the qualified B08 measurements for Improve,
Model Runner and Ada Quality Summary only while their source inventories
and retained evidence still agree. The controller checks each pinned
manifest, receipt, coverage record and production inventory. The original
B08 verification still checks every archived file.
