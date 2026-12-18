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
