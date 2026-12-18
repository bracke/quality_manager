# Phase 12 inventory audits

Quality Manager owns TASK-12B-09 (TASK-028). Its prerequisite is the
snapshot audit TASK-027, generation 1, INV-000030. Ada Quality owns
TASK-12C-01 (TASK-033), which depends on the safety audit TASK-019,
generation 1, INV-000022. Both document audits run in Quality Manager.

Quality Manager also owns the two successor tasks. The publication audit
(TASK-12B-10, TASK-029) requires TASK-028 generation 1 and INV-000031.
The graph audit (TASK-12C-02, TASK-034) requires TASK-033 generation 1
and INV-000032. See [the implementation contract](portfolio-publication.md).

The schedule audit (TASK-12B-11, TASK-030) requires TASK-029 generation 1
and INV-000033. The algorithms audit (TASK-12C-03, TASK-035) requires
TASK-034 generation 1 and INV-000034. The [schedule and query contract](backup-schedule-and-graph-queries.md)
describes the dry run and graph bounds.

The restore audit (TASK-12B-12, TASK-031) requires TASK-029 generation 1
and INV-000033. The invalidation audit (TASK-12C-04, TASK-036) requires
TASK-035 generation 1 and INV-000036. See the [staging and evidence
contract](restore-and-invalidation.md).

The drill audit (TASK-12B-13, TASK-032) checks all four generation 1
prerequisites. They are TASK-023 INV-000026, TASK-026 INV-000029,
TASK-030 INV-000035 and TASK-031 INV-000037. The overlay audit
(TASK-12C-05, TASK-037) requires TASK-036 generation 1 and INV-000038.
Both validate the upstream source manifests listed in their receipts.
See [observation and overlays](observation-drill-and-overlays.md).

The downstream audit (TASK-12C-06, TASK-038) requires the successful
overlay retry, TASK-037 generation 2 and INV-000041. The controller checks
that exact generation and the captured audit before admission. See
[mandatory consumer qualification](downstream-qualification.md).

The [scheduling audit](portfolio-scheduling.md) (TASK-12C-07, TASK-039)
requires TASK-038 generation 1 and INV-000042.

The [dependency report audit](dependency-reports.md) (TASK-12C-08,
TASK-040) requires TASK-039 generation 1 and INV-000043.

The [orchestration audit](dependency-orchestration.md) (TASK-12C-09,
TASK-041) requires all eight 12C receipts above, including the second
generation of TASK-037. Each prerequisite must occur exactly once. Keep
the eight captured audits, safety audit, dependency proof and coverage,
and the protected B08 snapshot proof alongside the orchestration evidence.

The [notification audit](notification-identities.md) (TASK-12D-01,
TASK-042) depends on the production configuration audit TASK-020
INV-000023 and the recovery drill TASK-032 INV-000039, both generation 1.
Keep both audit documents with the local proof and coverage summary.

The [inbox audit](notification-inbox.md) (TASK-12D-02, TASK-043)
requires TASK-042 generation 1 and INV-000046.

The [delivery audit](notification-delivery.md) (TASK-12D-03, TASK-044)
requires TASK-043 generation 1 and INV-000047.

The [local delivery audit](notification-local.md) (TASK-12D-04, TASK-045)
requires TASK-044 generation 1 and INV-000048.

The [transport audit](notification-transports.md) (TASK-12D-05, TASK-046)
requires TASK-045 generation 1 and INV-000049.

The [summary audit](notification-summaries.md) (TASK-12D-06, TASK-047)
requires TASK-043 generation 1 and INV-000047. Periodic reporting depends
on the inbox contract and can run without an external transport.

The [controls audit](notification-controls.md) (TASK-12D-07, TASK-048)
requires TASK-047 generation 1 and INV-000051.

The [capability audit](resource-capabilities.md) (TASK-12D-08, TASK-049)
requires TASK-020 INV-000023 and TASK-032 INV-000039, both generation 1.
Keep the production configuration and drill audits, the protected snapshot
proof and the Model Runner producer artifacts available.

The [capacity estimate](resource-estimates.md) audit for TASK-12D-09 (TASK-050)
requires TASK-049 generation 1 INV-000053 and the exact capability audit.

The [reservation](resource-reservations.md) audit for TASK-12D-10 (TASK-051)
requires TASK-050 generation 1 INV-000054 and the exact estimate audit.

The [admission](resource-admission.md) audit for TASK-12D-11 (TASK-052)
requires TASK-051 generation 1 INV-000055 and the exact reservation audit.

The [deferral](resource-recovery.md) audit for TASK-12D-12 (TASK-053)
requires TASK-052 generation 1 INV-000056 and the exact admission audit.

The [explanation](resource-explanations.md) audit for TASK-12D-13 (TASK-054)
requires TASK-053 generation 1 INV-000057 and the exact deferral audit.

The [health](service-health.md) audit for TASK-12D-14 (TASK-055)
requires TASK-054 generation 1 INV-000058 and TASK-048 generation 1 INV-000052.
Keep both the explanation and controls audits available.

The [supervisor](independent-supervisor.md) audit for TASK-12D-15 (TASK-056)
requires TASK-055 generation 1 INV-000059 and the exact health audit.

The [gating](health-admission.md) audit for TASK-12D-16 (TASK-057)
requires TASK-056 generation 1 INV-000060 and the exact supervisor audit.

The [supervision](supervision-qualification.md) audit for TASK-12D-17 (TASK-058)
requires TASK-057 generation 1 INV-000061 and the exact gating audit.

The [contract](qualification-contract.md) audit for TASK-12E-01 (TASK-059)
requires TASK-058 generation 1 INV-000062 and the exact supervision audit.

The [workflow](qualification-workflows.md) audit for TASK-12E-02 (TASK-060)
requires TASK-059 generation 1 INV-000063 and the exact contract audit.

The [stages](qualification-stages.md) audit for TASK-12E-03 (TASK-061)
requires TASK-060 generation 1 INV-000064 and the exact workflow audit.

The [metrics](qualification-metrics.md) audit for TASK-12E-04 (TASK-062)
requires TASK-061 generation 1 INV-000065 and the exact stages audit.

The [signatures](qualification-reports.md) audit for TASK-12E-05 (TASK-063)
requires TASK-062 generation 1 INV-000066 and the exact metrics audit.

Substitute `backup`, `dependency`, `publication`, `graph`, `schedule`,
`algorithms`, `restore`, `invalidation`, `drill`, `overlay`, `downstream`, `scheduling`, `reports`, `orchestration`,
`notification`, `inbox`, `delivery`, `local`, `transport`, `summary`, `controls`, `capability`, `estimate`, `reservation`, `admission`, `deferral`, `explanation`, `health`, `supervisor`, `gating`, `supervision`, `contract`, `workflow`, `stages`, `metrics` or `signatures` for NAME.
Run from the programme root using the qualified sibling checkouts under
`/home/bent/Projekte/Ada`.

```text
tools/bin/phase12_native check-NAME-owner PROOF SHA256
tools/bin/phase12_native prepare-NAME CATALOG PROJECT TEMPLATE PROOF MODEL
model_runner work inspect --project PROJECT --task TASK --format json
model_runner work execute ...
tools/bin/phase12_native check-NAME-audit PROOF SHA256
tools/bin/phase12_native verify-NAME CATALOG PROJECT TEMPLATE
```

The operator supplies the reviewed `docs/phase12/NAME-inventory-proof.json`
and `docs/phase12/NAME-inventory-coverage.txt` from the qualification run.
Keep these local evidence files with the preceding native audit. The
controller pins each proof digest and checks the corresponding coverage
envelope, prior audit bytes, owner history and live Ada sources. The
source manifest hashes sorted relative paths under `src` ending in
`.ads` or `.adb` using the GNU SHA-256 text format and bytewise ordering.

Admission requires an unexecuted task, the exact completed prerequisite,
the configured model and an absent audit. The controller runs the owner
check before granting write access to one audit document. It preserves
the generic write denial and all seven gates. The model may read only
the proof and audit. The task has a limit of 1,200 seconds.

Use the inspected identities and a unique operation ID as described in
[the headless contract](../../../model_runner/docs/headless-work.md).
A document check alone cannot certify work. Independent verification
requires a captured current-generation model result, the single expected
file and the matching profile. No audit authorizes publication,
production activation or writes to the dedicated backup drive.
