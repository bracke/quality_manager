# TASK-12B-03 deployment installation contract

Status: implementation in qualification; no completed native task or production credit yet.
B02 prerequisite is complete through all seven native gates on f9131ee5.

`deployment-plan` requires explicit absolute `--config`, `--deployment-evidence`,
`--deployment-request`, and `--deployment-policy` paths and `--format json`.
It performs fresh read-only supported owner inspection and emits one complete deterministic plan.
`deployment-apply` takes the exact exported `--deployment-plan`, the independent
`--deployment-policy`, and a separate `--deployment-authority` with its `.sig` sidecar.
It does not regenerate intent from mutable planning inputs.

All documents are closed version-one JSON; duplicate/unknown fields, incompatible types and versions,
missing inputs, substituted hashes and persistent identities refuse. Plans are at most 16,384 bytes,
single line, and bind full SHA-256 identities. The bounded file reader refuses nonregular final entries.
Generated service paths support absolute ASCII alphanumeric paths plus slash, dot, underscore and
hyphen, with no traversal, symbolic ancestors, control characters or systemd expansion syntax.
Unsupported paths refuse explicitly. Existing operating-system user/group names are resolved through
Hostkit's supported public metadata API. This initial installation contract supports the current
owner's service account and the deployment root's existing group; it does not create accounts,
change existing permissions or install across user identities.

The independently selected policy pins deployment root/identity, coordinator UUID, reviewed evidence
SHA-256, operator public-key path and SHA-256, grant lifetime (1–3,600 seconds), and activation=false.
Policy and key must be independently owned, protected against group/other writes and outside the
deployment root. The root must belong to the current account and refuse group/other writes.
Trust is relative to that explicitly selected operator policy, not a key supplied by a request or grant.
No claim is made against a malicious process already holding the operator's same filesystem authority.

The signed authorization body binds kind `deployment-installation-authorization`, purpose `install-only`,
deployment identity, exact full plan SHA-256, exact policy SHA-256 and issued/expires bounds.
The caller supplies trusted current Unix seconds; the CLI obtains the system clock itself.
Existing Release_Artifacts generic detached Ed25519 signing/verification is reused. Its historical
signature container label conveys no deployment permission: only the separately checked closed
installation body establishes the exact permitted action. Ordinary release signatures, wrong keys,
wrong purposes and out-of-window grants cannot authorize installation or activation.

Application publishes create-only content-addressed bundles below `root/releases/BUNDLE_SHA256`:

- `bin/quality-manager` and `bin/qm_improve_state_identity` (0700).
- Exact selected `config/production.json` (0600).
- `systemd/quality-manager.service` (0600), and a matching timer (0600) for timer mode.

The bundle digest length-frames configuration, request, evidence, policy, account/mode and source
bindings before rendering units. The complete plan has a separate SHA-256 identity. No circular
self-hash or claimed hash stands in for byte inspection. Existing exact content/owner/mode is adopted;
a differing file or symbolic alias refuses without replacement. File publication uses a private,
exclusive temporary entry, descriptor sync and atomic no-replace move, then directory sync.
Recovery explicitly syncs an adopted exact file and its containing directory before advancing the journal.
Cancellation can occur after no-replace publication and before directory sync; the unchanged exact retry
therefore establishes durability even when a prior publication did not complete its final sync.
New directories use Hostkit.Private_Paths atomically; Ada's portable Create_Directory form does not
establish Linux modes and is not used as a permission guarantee.

Authorization and source/target preflight precede writable coordinator opening. The explicit
Require_Existing storage option refuses missing carriers and parents without initialization.
The existing coordinator schema, operation identity, full immutable request binding, journal lifecycle
and fenced exclusive root lease are reused. Each application has a distinct random owner UUID.
No database transaction spans filesystem work. Intent is durable before publication. Cancellation,
crash or conflict retains the original journal intent. A valid exact retry revalidates sources,
leases and external file identities, adopts exact existing files, and commits only a complete bundle.
A committed replay still checks installed bytes/modes rather than blindly returning success.
There is no destructive automatic rollback, live-release replacement or history rewrite.

Application never invokes systemctl, starts/enables services, installs system units globally or changes
an active-release pointer. Production activation remains a separate explicit authorization requirement.
Isolated tests use explicitly simulated owner responses and test-only signing keys with real crypto,
real coordinator storage and actual reversible filesystem publication. They supply no production credit.
Full owning coverage, SDK checks, proof/docs/release, actual owner exercise and native workflow
qualification remain required before this task or its successor can be marked complete.

The owning Linux durability regression requires `/usr/bin/strace` and permission to trace its own child.
It runs the actual isolated AUnit installation/recovery scenario and observes successful `fsync` calls
on the adopted published binary followed by its containing directory. The before version completed
installation/recovery but failed this assertion (351 sync calls, no sync of the adopted binary).
The test does not replace filesystem APIs, inject a fake durability response or grant operational authority.
The managed sandbox denies ptrace, so this check runs in the authorized local qualification environment.
