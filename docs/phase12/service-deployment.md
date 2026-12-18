# Inspected service deployment and recovery

The version-four systemd renderer binds its contract into the content-addressed bundle identity. Existing releases
remain create-only and are never overwritten by a changed renderer. Installation publishes files only; it does not
link, enable, start or activate a service.

The closed version-one installation request accepts `daemon`, `timer`, `user-daemon` and `user-timer`. The first two
produce system-manager units with the explicitly selected caller-owned service account and group. User modes
require the current non-root account and primary group, inherit that identity in its user manager, and add
`ConditionUser`, `ConditionGroup` and `PrivateUsers` guards. A user unit cannot start under the root system manager.
Unknown modes are refused. Older producers reject the new explicit user modes rather than treating them as system
units.

Each service start and recovery runs the existing read-only deployment doctor against the installed production
configuration and independently selected evidence before the coordinator runs. Missing evidence, unsupported
contracts and substituted owner identities refuse startup. Observation remains dry-run.
The supervised configuration requires a timer and the independently pinned
[assessment and planning inputs](supervised-maintenance.md). Daemons use systemd's
five-second failure restart delay and a maximum of three starts in sixty seconds; timers use the existing schedule.

`PrivateTmp`, `NoNewPrivileges` and strict system protection remain enabled. The exact deployment root and required
read-only evidence, owner tools, policies and separately selected Improve identity helper are made visible inside
the private namespace. Unsupported paths or accounts refuse installation instead of silently dropping hardening.

Qualification uses a uniquely named, runtime-only user unit in an isolated real-owner environment, verifies the
main executable before killing that test process, observes native recovery and clean stop, and checks startup
refusals and the native restart limit. It restores changed test evidence, preserves state bytes and modes, and
removes only its own verified runtime link. Test operator signing authority is explicitly simulated. These checks
provide no production project, remediation, scheduled-day or activation credit.
