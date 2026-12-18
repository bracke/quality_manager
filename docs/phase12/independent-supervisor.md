# Independent coordinator probe

TASK-12D-15 supplies `Quality_Manager.Health.Supervisor.Inspect` for an
independent Linux supervisor. Capture the deployment, coordinator store,
PID and Hostkit process identity at service launch from the trusted
service manager. Keep that registration outside the coordinator's
control. Inspect from another process in the same PID namespace.

The supplied heartbeat must match the full registration. Missing pulses
use the registration and timestamp zero. Future pulses and self-probes
are invalid. The observer uses its own clock and reads kernel process
presence and boot/start identity independently. Absence, PID replacement
or stale pulses report failure. Inconclusive host probes report unknown.
Even a current heartbeat cannot mask a missing process.

Use the returned reading as the coordinator check in the health snapshot.
A successful probe result means the observation is valid. Consult its
diagnosis and component state before deciding service availability.
The probe cannot guarantee continued liveness after observation.

The isolated test observed a real child before and after exit and
substituted the expected start identity to exercise PID reuse. This
contract installs no service, sends no notification and grants no
restart or activation authority.

## Live user timer on 18 December 2026

The approved supervised assessment and planning timer now runs bundle
`1b7bed0a44585ca4149f13434a9cb6f5a2857058b3ef4a3161adf24963c6640a`.
The configuration, deployment policy, evidence and timer schedule are
unchanged. The prior bundle remains available. When preparing installation,
save the exact JSON plan without the CLI's trailing newline before hashing
and signing. Application rejects even an extra newline.

After the pinned deployment inspection, a systemd invocation atomically
publishes `STATE/coordinator.pulse`. Its frames bind the UTC checkpoint,
invocation ID, deployment pin, store, PID and Hostkit process identity.
A staged detached grant without a request opens a bounded 15-second window
for an independent observer to capture the checkpoint and publish the
request last. Missing requests after that wait fail. All normal request,
signature, freshness, resource and project checks remain mandatory.

Build `tools/coordinator_monitor.gpr` and invoke
`qm_coordinator_monitor CONFIG DEPLOYMENT STORE PIN CONFIG_SHA256`.
Use the independent installation inputs. The observer reads the user
manager's MainPID and InvocationID and rechecks them after the kernel
probe. Only RESPONSIVE carries positive live evidence. Missing, changed
or malformed checkpoints cannot authorize work. The monitor has no signing
key, job submission path, restart authority or external delivery.

The separate `quality-manager-monitor.timer` runs every 30 seconds. Between
invocations it checks the last exit status, timer state and the age of the
last completion against 420 seconds (300-second schedule, 60-second
coalescing allowance and 60-second health threshold). An idle result has
no live evidence. A transition during a probe can produce an unverified
result. A short job can finish between scheduled probes. For dispatch,
invoke the observer during the grant window and require a live reading.
A checkpoint records progress at inspection only. Long-running work needs
fresh progress evidence before any additional admission.

The instrumented coordinator suite passed 53 of 53 tests. Coverage was
50 of 53 lines in the heartbeat package and 154 of 158 in the service.
The fixture checked a real child, a replaced process, missing evidence,
invocation and pin substitution and an unsigned pending grant. GNATdoc
and journal flow analysis passed. The first installed checkpoint matched
the service manager's recorded PID and invocation. The scheduled observer
confirmed a successful idle interval. No real job grant was issued.

Two early samples coincided with startup, before the service published
its checkpoint. The user manager now retries an unsuccessful monitor
invocation at five-second intervals with at most four starts per
28 seconds. Only the observer retries. The coordinator receives no
restart or dispatch authority from this mechanism.

After the [independent source scans](independent-source-scans.md),
revision `94ea765800858ba96451aeade5c3902316c413f1` separated grant
waiting from request processing. All 78 AUnit cases passed across
the coordinator, storage, snapshot contracts, workflow and registration
suites. The independent Ada Quality coverage inventory measured
19,843 of 21,525 production lines (92.18 percent) across 92 units.
The release checklist and candidate checks passed. Candidate actions
were scripted. Deployment verified the revised heartbeat against the
user manager and retained the assessment and planning permissions.

## Progress during owner calls

The first live Ada Quality Summary assessment outlasted the initial
checkpoint. The independent monitor correctly rejected the expired
checkpoint even while the owner was compiling. The service now publishes
progress from the coordinator's own bounded process polling loop at
the configured health sampling interval. A stalled poll cannot renew
the checkpoint. The task-local guard preserves any existing fence,
refuses a failed publication and restores the original fence on exit.
No lease, grant, resource sample or signed health evidence is extended.

The strict build and 53 coordinator tests passed under an invocation ID.
The service driver covered 172 of 176 executable lines. The changed
production source scan found zero violations. Documentation generation
and journal flow analysis passed.
