# B02 deployment inspection

Production configuration uses `quality-manager --config CONFIG doctor --deployment-evidence /absolute/EVIDENCE.json
--format json` (one command line). The explicit evidence file follows
`schemas/phase12-deployment-evidence.schema.json`; it is bounded to 65,536 bytes, refuses duplicate and unknown fields,
and never acquires expected identities from its own inspection results. Supply independently reviewed deployment and
persistent coordinator/Ada Quality/Improve identities, all five qualified executable SHA-256 digests, and the absolute
path and qualified SHA-256 of `qm_improve_state_identity`. Missing evidence refuses production readiness. Legacy TOML
foundation inspection retains its existing behavior and does not accept a production evidence option.

The optional `tools/improve_state_identity.gpr` adapter uses supported `Improve.Storage.Open(Writable => False)` and
`Identity` APIs. It reports schema version 1, kind `improve-state-identity`, state schema version 8 and the persistent
UUID. The coordinator validates its exact executable bytes before and after bounded execution. The root coordinator
build keeps Improve SDK linkage optional; no private persistence reader is introduced.

Inspection requires existing directories and ordinary carriers/policies, owner permissions, canonical identities and
separate state/backup/staging/carrier locations (including symbolic and hard links). It binds filesystem identities and
permissions, every executable, policy bytes, persistent owner identities and supported versioned capability/report/status
responses. It repeats filesystem, executable and policy checks after probes and rejects changes. Supported contracts
are coordinator schema 3, Ada Quality statistics schema 2 with canonical persistent UUID, Summary schema 1 with Ada
Quality schema 8 provenance and snapshot, Improve status schema 2 with project inventory, and model_runner work
capabilities schema 1 with qualified integration v2. The native evidence adapter is bound to the exact qualified producer
executable; inspection does not invent an unsupported capabilities command for that adapter.

Only complete inspection publishes an accepted observation and `deployment_inspection_sha256`. Refusals clear the
entire observation. Inspection does not initialize, migrate, repair or change state/permissions, start services, send
notifications, execute remediation or authorize integration/production activation. A readiness observation is an input
binding, not continuing authority after input changes; repeat inspection before consumption.

Owning AUnit coverage includes the captured false-ready production doctor regression, complete and refused simulated
contract observations, identity/digest/schema/shape errors, missing paths, permission refusal, alias/special-file checks,
policy drift, deterministic replay and preserved database bytes. `tests/deployment_owner.gpr` exercises the real optional
Improve storage boundary with real persisted UUIDs and read-only/missing-state checks. Qualification additionally runs
production doctor against real isolated owner stores and the qualified local executables, checking every file byte and
mode. Simulated responses do not replace that owner acceptance or the separately captured native programme audit.
