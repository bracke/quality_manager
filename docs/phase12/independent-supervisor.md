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
`76734a72f799bd40c37daa9a498d743bac418c78acd9746e47d03c409812d49f`.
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
50 of 53 lines in the heartbeat package and 147 of 151 in the service.
The fixture checked a real child, a replaced process, missing evidence,
invocation and pin substitution and an unsigned pending grant. GNATdoc
and journal flow analysis passed. The first installed checkpoint matched
the service manager's recorded PID and invocation. The scheduled observer
confirmed a successful idle interval. No real job grant was issued.
