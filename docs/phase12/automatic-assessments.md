# Automatic supervised assessments

The user timer checks five registered projects every five minutes. It runs
one job at a time through the isolated assessment service. The next scan
starts after the last project selected, so a busy project cannot monopolize
the queue. A scan compares the current Ada Quality source fingerprint with
the last verified one, initially taken from the reviewed baseline. The
driver refreshes missing, incomplete or stale coverage across all five projects
before submission when the profile pins coverage_refresh_sha,
coverage_project_sha and coverage_report_sha. The coverage-enabled switch
must be present. The driver invokes Model Runner's compiled Ada launcher
`tools/phase12/bin/phase12_run` with `tools/phase12/bin/coverage_refresh`
as its command. The collector builds and tests in isolation, checks the
production inventory and uses each producer's exit status.
The driver checks source, toolchain and the previous report before atomic
publication. A failed refresh defers submission without spending an attempt.
Before starting a refresh, the driver saves the next project number. A failed
or interrupted collector therefore yields the next turn to its peers.
An incomplete assessment waits for changed source, coverage or dependencies.
The driver checks the shared Phase 12 lock before refreshing coverage,
before exporting a request and again before signing it. A busy workspace
defers the scan to the next tick. The launcher still checks the lock when
it starts, including when another job acquires it between probes.

Ada Quality runs its own coverage driver with a private Git baseline. The
tracked reports satisfy its release file checks. Only the matching pair
from the fresh output directory may be published. The stability file is
renamed first and the summary last. A mismatched pair triggers a new
refresh on the next scan. Ada Quality Summary runs its own instrumented
suite and coverage producer. Both projects keep their native coverage
thresholds. A failed producer leaves the previous evidence in place.

The operator must authorize unattended assessment signing before enabling
the timer. The service uses the existing operator key in place. The
assessment worker still cannot read it. The pinned profile fixes the
registered paths, project identities, onboarding revisions, policies,
toolchain, executable hashes, coordinator, deployment and backup receipt.
An installation change requires review and a new profile digest. Source
changes alone can trigger work. A changed gcov summary also triggers a new assessment so Improve can
recheck coverage without waiting for a source edit. Evidence changes preserve
the retry delay. For newly incomplete assessments, the driver retains the
dependency digest from the original Ada Quality request. A change to the
resolved Alire lock state or a local dependency source can reopen that
assessment. Missing or inconsistent lock evidence blocks retry. Existing
80-character records lack a dependency digest and still require changed
source or coverage. Verified assessments retain their normal trigger rules.

## Build and installation

Build the Model Runner Phase 12 Ada tools first. The driver requires
`launcher_sha` to match `root4/tools/phase12/bin/phase12_run`. The live audit
worker uses the same launcher and pin. For managed coverage, pin
`root4/tools/phase12/bin/coverage_refresh` as `coverage_refresh_sha`.
The launcher executes this file directly with the project number, source
fingerprint, toolchain fingerprint and Ada Quality executable path. The
collector includes the cache comparison code. Do not create or run scripts for assessment,
coverage or deployment. Use the compiled Ada programs directly. Keep the project and report pins in force.

Rebuild the driver and audit worker and review their profiles together.
Existing script digests will fail validation. Keep the old deployment and
its lock file intact until outstanding jobs finish. Switch the profile
digests together with the new executables before starting the next cycle.

Build tools/automatic_assessment.gpr using Alire with the sibling Ada
Quality project available. Run qm_automatic_assessment --self-test. Install
the executable under ~/.local/lib/quality-manager/automatic with the name
driver- followed by the first twelve hex digits of its SHA-256. Install the
pinned assessment request, capacity and monitor helpers alongside it as
request, capacity and monitor.

Keep profile.json in ~/.config/quality-manager/automatic with private
permissions. Use the reviewed deployment profile for this host. Run the
driver with --check PROFILE SHA256 to verify pins and display current
source fingerprints without signing. Render the two deploy/systemd/user
templates with the build ID and full profile digest before loading them.
Create the empty enabled file beside the profile only after authorization.
Enable quality-manager-automatic.timer in the user manager. The isolated
system service, timer and path watcher must already be installed.

Pin each changed onboarding revision alongside its effective policy hash
in the reviewed profile. For project 5, set `revision5` to the positive
integer returned by onboarding and `policy5` to the corresponding effective
policy digest. A missing revision retains the original revision 2 pin.
Recompute the profile digest in the user service. The driver never adopts
a revision or policy from the unsigned request.

## Model Runner and idle worker checks

Project 4 uses the Linux gcov build inside the private Phase 12 sandbox.
The Linux x86-64 inventory follows the platform directories in
`model_runner.gpr`. The fingerprint includes the other platforms too.
The portable test batch runs with `test --sandbox-coverage`. The collector
runs the interactive test separately and runs the snapshot suite.
Four nested confinement tests and one native device test require dedicated
environments. They remain in the full suite. This report measures all
production units, with no credit for outside runs. The driver allows
two hours for this collector. An unsuccessful test or a
source change prevents publication. Pin the updated collector digest in
the profile before starting the timer.

For the system assessment service, render the Model Runner template
`tools/automatic_integration/80-queued-work.conf.in` with the absolute
operator home replacing `@HOME@`. Install as `80-queued-work.conf` in
the service drop-in directory and reload systemd. The path watcher and
timer remain enabled. An intent or a final request can start the worker.
Empty timer and cleanup wakeups skip the coordinator database entirely.
The user driver holds the shared planner lock through signed dispatch.

Install the serial schedule guards together with the assessment driver.
Every stage except automatic assessment must skip a queue containing
`grant`, `intent.json` or `request.json`. A capacity deferral before final
publication can leave the worker inspecting an intent. Under the coordinator
lock the driver checks the persisted job, signature and queue hard links,
then unlinks only that intent. This prevents timer reactivation. A worker
already waiting for a final request may still report a failed inspection.

While the worker exits, the grant remains in place and the next cycle
resumes withdrawal. After two idle observations the driver rechecks ownership
and worker state before removing the remaining links. The normal ledger
reconciliation determines whether admission occurred and schedules retries.
A final request, a different owner or a mismatched link prevents withdrawal.
Run the driver self-test and the Model Runner serial schedule tests before
upgrading. Keep the system worker's queued-work conditions in place.

Run the independent coordinator monitor with the trailing `--assessment`
argument for the system worker. A recent skipped check only counts as idle
with an empty queue, enabled deployment, waiting timer and watcher, and
a successful previous worker exit. Active workers still need a live pulse.

## Portfolio inspection deadlines

The deployment check gives `improve status --all` 360 seconds to read the
portfolio. The assessment driver allows 450 seconds for request export,
including the other probes. The ten-minute request lifetime starts after
export inspection and includes both worker inspections. The worker still
enforces the deployment policy and the resource observation freshness limit.
When the capacity probe explicitly defers for CPU utilization, the driver
discards the entire observation set. Each retry samples the full interval
and reruns the model and store probes under the same worker identity and
original deadline. Partial output, timeouts and other refusals do not
qualify for this retry. No observation timestamp is carried forward.

### Diagnosing CPU retries

Inspect the user service journal with
`journalctl --user -u quality-manager-automatic.service -n 40`.

- `CPU utilization high, discarding the observation set` means the capacity
  probe exited with status 1, empty standard output and exactly
  `defer for CPU utilization` followed by a newline on standard error.
- `collecting a new observation set for` marks another sampling attempt.
  The driver checks that the same worker is still present and that more
  than 12 seconds remain on the grant. Stale observations can also cause
  this message.
- `grant too short to refresh observations` ends the attempt. The driver
  cannot extend the grant or publish the discarded measurements.
- `submitted` confirms publication of the request. Check the worker result
  separately before treating the assessment as complete.

Only archived evidence checks accept expired five-minute requests. A timeout
produces no approval or usable plan.

When source changes after measurement, the scheduler can retire a pending
plan even after refused retries. It verifies every signed retry against the
same work generation and checks the sealed capacity decisions. Each must
show a refusal within the grant period, a zero fence and no reservation.
The worker must be idle and the original reservation expired or released.
Missing receipts or uncertain outcomes keep the reservation in place.

The driver and request exporter are separate executables. Rebuild both,
update the request digest and tools path in the profile, then pin the new
profile digest in the user service. Rebuild the installer, plan worker and
qualification worker as well, since they link the deployment checks directly.
The isolated system service uses a separately approved coordinator binary.

## Independent coverage and automatic recovery

Install the prepare service and timer alongside the automatic service and
timer. Substitute the same driver build ID everywhere. Configure
`assessment-profile.env` with the absolute `ASSESSMENT_PROFILE` and its
`ASSESSMENT_DIGEST`. The two drivers must use the same enrolled profile.
Enable both user timers. Keep the compatibility mode `--run` for installations
without the separate preparation timer.

The preparation timer runs `--prepare` outside the coordinator lock. It
rotates a separate coverage cursor, skips projects with a signed repair and
can work alongside a supervised request for a different registered project.
It checks the target again before publishing a summary. It never opens the
coordinator database. Both dispatch modes skip stale reports and can
select another ready project.

### Concurrent supervised assessments

The parallel service runs `--parallel` under the coordinator lock and
`--drain` outside it. The system worker commits the producer intent,
takes the assessed project's execution and integration leases and releases
the global lease and database handle during the producer call. The capacity
reservation remains charged. Reopening requires the same installation.
The worker takes a new global fence and verifies both original project
fences and the exact project, work and journal records before adoption.
A conflicting update, timeout or lost fence leaves the intent available
for reconciliation. The worker must look up the existing producer receipt
before considering further execution.

The user driver checks the live capacity owner, both project leases,
released global lease and original worker PID before yielding flock.
The runtime directory holds a project exclusion and the worker PID.
The drain step requests only other enrolled repairs, waits for the original
worker and cleans only the matching signed queue links. The planner also
checks the project exclusion after it takes flock. Other writers still
serialize their commits. A worker without this reservation protocol keeps
the driver in its serialized path.

Deploy the matching Ada Quality executable, Quality Manager worker,
driver, Model Runner repair planner and rendered user service templates
together. Complete the existing signed release inspection and pin updates
first. Keep assessment and repair services idle during the unit change.
The parallel template requires the private runtime directory and both
commands. For a serialized installation retain `--dispatch` with its
original ordering. No existing signed binary or deployment pin changes
automatically.

Install `quality-manager-retry@.timer` without enabling any instances.
Render `quality-manager-recovery.conf` as a drop-in for each enrolled
low-risk repair service. For a measurement service replace %N with its
parent repair service name without the .service suffix. The automatic and
prepare templates already include their own recovery hooks.

On timeout, watchdog failure, signal, core dump or out-of-memory termination,
the stop hook requests a single delayed start of the owning service. It
also verifies a remaining signed five-hour delegation and schedules the
planner if it has expired. After 90 seconds the owning service rechecks
enrollment and persistent state. The planner must validate the current
assessment, policy and task before issuing a new delegation. No timeout
resets attempt counts or authorizes another model execution. An ordinary
nonzero exit alone does not trigger this accelerated restart. The regular
timers and existing reconciliation rules still apply.

## Operations

Check the user journal for quality-manager-automatic.service and the
system journal for quality-manager-assessment.service. Remove the enabled
marker or stop the user timer to pause new scans. Let an active assessment
finish. Keep its state files and signed job directories intact across
restarts. The driver removes only its own queue links. It retains the
request and health evidence under the job digest for audit.

Automatic assessments and planning resumptions have no attempt cap.
Saved counts remain readable across upgrades, including projects previously
stopped at three attempts. A failed assessment or deferred admission gets a
retry after 5, 10, 20, 40 and then 60 minutes. The driver persists the next
eligible time and advances the project cursor so other work can proceed.
A verified assessment clears the delay. A changed source starts a new
sequence once any outstanding work has been reconciled.

A dispatch without a cycle, work item or reservation does not count as a
producer attempt. Missing or ambiguous evidence of an existing operation
still blocks replay. An inconclusive assessment requires changed evidence.
The driver checks the original producer binding before requesting failure
reconciliation. It releases capacity only after confirming the signed
failure event, failed work, closed cycle and reservation generation.
Repeated reconciliations verify the archived grant and the live generation.
Every dispatch requires a fresh signed request and current observations.
The timer cannot sign remediation execution, integration or activation.

## Signed plan refused before execution

If the live plan differs from the signed assessment request, the driver
checks the original expired signature and project binding. Only an initial
dispatch with the exact plan refusal, no producer journal or measurement,
a released first reservation, an idle worker and an empty handoff queue
qualifies. A resumed operation or any other intervention stays on hold.

The driver marks the old work superseded and closes its coordination cycle.
It preserves the refusal event and can finish an interrupted retirement
from its recorded receipt. The next assessment uses fresh coverage checks,
observations and a new signed request. A changed source is immediately
eligible. Unchanged sources follow the normal retry delay.
Use `--inspect-stale PROFILE DIGEST PROJECT_NUMBER` to check eligibility
without changing work or scheduler state.

## Stale planning recovery

A completed assessment can still be waiting for planning when its source
changes. For an original job with no resumption, the driver checks the
archived signature, project, source, producer outcome and exact measured
event. The old configuration digest is checked against the signed historical
request. Current dispatches always require the active deployment digest.
Use `--inspect-stale PROFILE DIGEST PROJECT_NUMBER` for a read-only check.
It verifies the committed producer journal and identifies an expired
original reservation without releasing it.

Under the coordinator lease the driver rechecks the work generation,
current source, empty handoff queue and idle worker. If capacity is still
reserved, only an expired first generation with matching job, holder and
deadline can be released through the sealed storage transaction. The
driver records the old planning outcome as inconclusive and completes
that coordination cycle. The measured result remains historical. Current
coverage and a fresh assessment are still required. An ambiguous handoff
or missing receipt keeps the job open.

The two user drivers share the host temporary directory for process
captures. Their capture names include the process ID because UUID seeds can
coincide when timers fire together. Both drivers invoke the private Phase 12
launcher. Adding systemd PrivateTmp to either driver blocked bubblewrap on
the enrolled host.

## Coverage selection

Each preparation tick checks eligibility before comparing project sizes. The
previous gcov inventory supplies the estimated line count. A project with
no usable estimate gets an early discovery turn. The smallest eligible
project goes first, with the rotating cursor breaking ties. The driver
persists one served bit per project in `coverage-served` before collection.
When all currently eligible projects have had a turn, a new round starts.
A failed small project cannot keep a continuously ready large one waiting.
Exclusion for active work, probe priority and all report checks still apply.

## Recovery observations

Preparation records the intended report digest before publication. If the
process stops after the final rename, the next signed assessment can recover
the receipt only after checking the on-disk report, source and stability
requirements. The original signed job is linked to the active incident and
report. Its completion requires verified work, the matching completion event
and a measured run for the same project. `--check` reports the fresh report
and the verified successor separately. A verified assessment may still
contain violations and does not establish that a repair was integrated.

The independent watch tracks when it first observed each distinct verified
assessment job. Replaying a journal message cannot reset its age. A new
observer reports the age as unavailable until it sees a verified assessment.
Capacity waits, missing assessments, completed collections and publication
checks that selected no work do not reset this clock.

The preparation driver records immutable incident events and an atomic
head per project in the automatic spool. A changed source, toolchain or
profile makes the next check eligible immediately. Repeated build or
prerequisite test failures defer the unchanged check for a day. Other
transient failures use a delay from one minute to one hour. A busy
workspace costs no repair attempt. A separate report receipt indicates
that coverage was produced. Completion still requires verification of the
interrupted work.

Set `incident_planner_sha` to the full SHA-256 of the installed
`incident-plan-<first 12 hex digits>` in the automatic binary directory.
The driver checks the binary and the returned proposal digest and source
before recording a proposal. Planner failure leaves the incident open.
The separate recovery watch timer reads the user journal and saves its
cursor and linked observations under the quality-manager-recovery state
directory. Install the watch binary as `watch-<first 12 hex digits>` and
render the service with that build ID. The watch needs no coordinator
database or signing key. An idle timer or a proposed repair cannot close
an incident.
