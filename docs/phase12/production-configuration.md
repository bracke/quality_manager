# Versioned production configuration — TASK-12B-01

`Quality_Manager.Config.Load` accepts the existing legacy TOML contract and the strict JSON
`phase12-production-config` version 1 contract. `.json` files are always treated as production contracts; otherwise
an opening JSON object selects the same parser. Legacy empty/default/optional-file semantics remain supported.
Legacy settings have `Production.Validated=False` and cannot satisfy production completeness checks.

Use `Load_Production(Path, Expected_Identity, Item, Result)` for deployment and onboarding. It requires a complete
production contract and the exact nonempty deployment identity selected by the caller. Any refusal returns the
entire conservative `Defaults` record. Wrong identities and unsupported formats never publish partial settings.
The schema is `schemas/phase12-production-config-v1.schema.json`; `config/production-observe.example.json` is a
noninstalled observation example. The example's paths are placeholders and establish no actual deployment evidence.

The existing Jsonlib parser enforces a 64 KiB input bound, depth eight, duplicate-member refusal and strict JSON.
Every object rejects unknown keys; required fields, scalar types, exact discriminator/version and numeric bounds
are checked. Native validation additionally checks distinct database paths, distinct installation/state/backup/
restore-staging paths, the global mode ceiling and a health timeout longer than its sampling interval. Path equality
here is lexical; deployment inspection must independently resolve filesystem identities and symbolic links.
The shared file reader refuses inputs over 4 MiB before allocating a buffer.

Deployment roots must be absolute, normalized, non-root paths. Runtime, state, backup and staging paths resolve
relative to that root; absolute paths remain absolute. Loading does not change the process directory or inspect,
create, migrate or modify services, databases, workflows, policies or project sources. It sends no notification.
The identity is an installation binding, not a credential or approval.

Modes are Disabled, Observe, Supervised and Autonomous, ordered from least to most requested authority. Observe
is the onboarding default; an explicit project mode can only restrict the configured global ceiling. Parsing a
mode never grants execution or integration permission. `Dry_Run` stays true for every production contract; later
operation requires its own current policy and operator checks. No configuration value authorizes activation.

Production resource admission remains enabled, unknown capacity defers, worker counts are upper bounds, and a
positive model memory estimate is mandatory. These are configuration values, not measured host/model capacity or
an admission decision. Current authoritative resource observations and atomic reservations remain later gates.
Backup retention is at least one requested recovery point; backup publication/retention must independently protect
the last validated recovery point. Restore staging is a separate path and confers no restoration authority.
External transport requires a nonempty authority reference, which the notification owner must verify before sending.

The parser performs validation only. Deployment/onboarding, coordinated backups, staged recovery, transport delivery,
resource admission and health supervision remain their own tasks and acceptance gates. Approved production numeric
thresholds and the not-started observation interval are unchanged.
