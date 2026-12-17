# Dependency state and candidate impact

TASK-12C-08 adds five JSON commands to `quality-manager dependencies`.
Build `quality_manager.gpr` and `tools/portfolio_sdk.gpr` with
`alr exec -- gprbuild -P` in the qualified environment. The second project
needs the Ada Quality dependency inventory, Improve, Summary and Model Runner
framework projects on the project search path. Keep `qm_dependencies` beside
`quality-manager`. The main executable resolves that sibling directly.
Run `quality-manager dependencies --help` for the argument list.

All commands require these four options in any order after the action.

| Option | Value |
| --- | --- |
| `--database` | Existing coordinator database path |
| `--coordinator` | Exact coordinator identity, exposed as `database_identity` by JSON status |
| `--assessment` | Durable Ada Quality database identity |
| `--generation` | Positive decimal portfolio generation |

For example, with those identities and paths in environment variables,
inspect a stored generation using

```sh
quality-manager dependencies graph --database "$DB" --coordinator "$COORDINATOR_ID" \
  --assessment "$ASSESSMENT_ID" --generation 1
```

| Action | Additional arguments | Result |
| --- | --- | --- |
| `refresh` | `--registry PATH` and optional repeated `--context PROJECT TEST\|BUILD\|TOOL ROOT` | Capture the registry, solved dependencies and named subcrates. Supply the complete context list on each refresh. Start at 1 and increment by one. Exact replay is idempotent. |
| `show` | `--project ID` | Registered project contexts with source identity, manifest and lock hashes, closure fingerprints and resolved dependencies |
| `graph` | None | All registered nodes and dependency-first strongly connected components. Targets reference a node key or an external dependency identity. Direct and indirect resolutions are distinguished. |
| `impact` | `--registry PATH --work WORK --candidate ID` | Direct and mandatory transitive consumer keys for the exact active candidate. Resolve keys using the same generation's graph. |
| `verify` | Impact arguments plus `--qualification SHA256` | Check the retained qualification and report each mandatory observation's evidence reference and digest. |

Only refresh opens the coordinator for writing. Reports use schema version
1 and kind `dependency-report`. A historical show or graph can have
`stored_head=false`. A stored head alone makes no claim about live sources.
Impact and verify require the head and compare a fresh registry snapshot,
including scoped inventories, without appending a generation. They accept
candidates being verified, qualified or awaiting integration. Verification
also requires the complete unexpired qualification, exact consumer set,
closure fingerprints and live lease group. It inspects retained evidence
without rerunning builds. Failure returns a nonzero exit status and a
diagnostic on stderr. No report authorizes integration.

Build the CLI pair before running `tests/state_snapshot_contracts.gpr`.
The cross-owner suite invokes both executables on a disposable registry.
The owner candidate suite exercises impact and verification before and
after lease release.
