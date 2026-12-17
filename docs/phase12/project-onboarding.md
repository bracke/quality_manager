# Project onboarding and preferences

TASK-12B-07 extends the existing coordinator project record with an `onboarding` content reference. Ada Quality
continues to own the project key, and the native SDK continues to own the native project identity. Registration
accepts an existing-state `Native_Workflows.Plan`; it checks the exact project root, coordinator identity and
current independently selected policy bytes. It neither creates a native workflow nor derives an identity from
a source digest or an Ada Quality database UUID.

Registration defaults to Observe, bounded to Disabled when the global ceiling is Disabled. Repeated registration
preserves the current preferences, revision and native identity. Preference updates require the current onboarding
revision, an exact operation identity and a mode within the supplied current global ceiling. The persisted action
map is the intersection of the requested and global permissions. Effective policy reapplies the current global
ceiling, including restrictions introduced after the preferences were saved.

Disabled permits no scheduled action. Observe permits assessment and planning within the global policy while
withholding publication, execution and integration. Supervised execution and integration require human
authorization. Autonomous retains both project and global restrictions. These preferences are configuration;
they do not authorize production activation, approve a remediation, waive candidate verification, or grant native
execution permissions. Existing independent approval, protection, execution and integration gates still apply.

Each accepted change writes the current project reference, immutable event and complete content in one database
transaction. The existing bounded blob storage retains the complete permission map and evidence without raising
the database page limit. SHA-256 references validate the descriptor, every chunk and the complete original bytes.
History includes the previous head, revision, request identity, policy digest, native identity and inspection
evidence. Exact operation replay appends nothing; changed requests cannot reuse an operation identity.

Assessment observation saves update only their own observation fields inside the existing current-record
transaction. They preserve onboarding references and unrelated project metadata. Failed history publication
rolls back project changes and newly staged content together. Missing content, incompatible history, stale
metadata fences and read-only writes fail without returning a usable partial onboarding snapshot.

The shipped `project-onboarding-v1.json` schema describes the complete immutable snapshot. The
`project-onboarding-event-v1.json` schema describes the compact event whose `snapshot` member resolves that
content. Both contracts are closed and explicitly configuration-only. The existing coordinator database schema
and record kinds are retained.

Owning tests first reproduced observation metadata loss through the public coordinator APIs. The same test source
passes after the repair, including exact observation replay and read-only reopen. Extended real SDK/coordinator
tests cover conservative defaults, native identity and task preservation, registration replay, all four modes,
global restrictions, stale revisions, changed replay, concurrent writers, actual failed publication rollback,
restart, read-only refusal, missing content and incompatible history. The project registry identity and operator
authority in these isolated fixtures are simulated; no production project, remediation or scheduled-day credit
is claimed. Final exact-source coverage and qualification evidence are recorded separately.
