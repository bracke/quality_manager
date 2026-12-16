# Authoritative project discovery

`Quality_Manager.Integrations.Quality.Discover_Eligible` consumes the committed
Ada Quality explicit read-only discovery contract. The caller supplies the
portfolio root and independently selected persistent database UUID. The adapter
uses the owner's existing discovery engine and registry eligibility; it does not
walk directories, register projects or maintain another registry.

The adapter validates the complete version-one inventory, including page extent,
unique positive project identities, paths and required enabled/removed flags.
It invokes `project discover ROOT --read-only --format json`, and never retries
without the flag. Only `registered` discoveries with matching IDs and paths and
an enabled, unremoved registry record become ephemeral eligible observations.
Unregistered `found` and known `missing` projects remain ineligible. Unknown
schemas/statuses, incomplete evidence, duplicated identities, path substitutions,
unsupported producers or changed persistent identities refuse the entire result.
A second inventory observation must match the first before observations return.
Failure publishes no partial result and does not mutate owner or coordinator state.

Maintenance also validates its complete authoritative inventory before renewing
leases, reconciling cycles, queueing work or persisting any project. A malformed
later row cannot leave earlier project or cycle writes behind.

The permanent AUnit tests cover eligibility, disabled/unregistered/missing
projects, partial pages, late invalid rows, duplicated identities, mismatched
paths and UUIDs, changed inventory/identity, unsupported contracts and empty
roots. Contract fixtures are simulated. The separate real-owner AUnit test uses
the qualified Ada Quality producer and an isolated explicitly initialized registry;
it checks exact registry bytes and refusal to create a missing registry. Tests
establish no production project, remediation or scheduled-day credit.
