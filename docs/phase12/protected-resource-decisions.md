# Protected resource decisions

TASK-12A-11 adds `Quality_Manager.Protection`, a conservative coordinator policy component. It does not execute
models, measure quality, export workspaces, approve Improve plans or integrate candidates. The owner adapters and
complete qualification consumer remain TASK-12A-12 through TASK-12A-14. Component fixtures are not real-model or
whole-programme qualification evidence.

`Assess` accepts exact work/candidate provenance and two complete, independently captured inventories. A trusted
adapter must validate owner manifests and completeness before constructing these inventories; a model's claimed
file list is not evidence. Version one accepts only regular files in strictly increasing canonical relative-path
order, lowercase SHA-256, exact byte length and executable status. Missing inventories, duplicates, traversal,
absolute paths, Git internals, control characters, symlinks, unsupported types and more than 10,000 files refuse the
decision. No truncation or partial-success result is allowed. Original AQ, original native and candidate AQ source
identities remain in their separate domains.

The ordered merge detects additions, removals, byte changes, size changes and executable changes. Path rules
accumulate protections rather than choosing a single category. Tests and fixtures require test-integrity authority;
coverage configuration and project files require coverage-control authority. Policies, release controls, public Ada
specifications, dependency/build manifests, native workflows/permissions and quality infrastructure have separate
actions. Build files retain overlapping coverage, release and dependency controls. Executable changes additionally
require native-permission authority. Unclassified changes, including ordinary Ada bodies whose semantics have not
been independently established, require explicit unknown-change review. This first version deliberately grants no
automatic semantic exemption. Reclassifying paths cannot turn a changed file into automatic authority.

The fixed maximum is `quality-manager-initial-maximum-v2`. New action values are appended, preserving prior enum
positions. The effective protection policy intersects the fixed maximum, global map and project map. Its digest
includes declared identities and every global, project and effective permission, so reusing a policy name cannot
hide a map change. A project restriction or human approval cannot override `Denied`; caller maps cannot turn a
protected action into `Allowed`.

The length-framed SHA-256 review request binds candidate qualification subject, immutable work digest, native
execution tuple/generation, qualified project, plan/revision/task/content, effective policy, original source manifest,
candidate manifest and both complete file inventories. `Assess` produces an inspectable request; it never sets
`Approved`. Approvals use the existing durable operator decision mechanism. Their content digest must be the exact
review request, their policy digest the exact effective protection policy, and their action
`protected-resource-v1:<ACTION_KIND>`. A publication grant, another action or a different candidate is insufficient.

`Decide` re-reads retained candidate/work and explicitly named immutable approval rows. Each required action needs
its own matching durable grant. Anonymous, future, unbounded, expired, rejected or revoked grants fail. Expiry is
exclusive, and the producer clock prevents a backdated caller from reviving expired authority. Extra unrelated
grants are rejected. The result binds the exact persisted grants, checked time and earliest expiry. With no changed
files it needs no modifying approval. No source, policy, workflow, approval or database row is mutated.

A decision is read-only evidence, not an integration capability. Its separate reads do not promise a transactional
snapshot of concurrent revocation. The eventual qualification/authorization consumer must recheck exact work,
inventories, effective policy, grant revocations/expiry, current source and fenced ownership at consumption. It must
not treat a previous `Approved` Boolean as sufficient authority. Durable qualification evidence and the native
integration guard belong to the subsequent prerequisite-gated tasks. Interactive native policy is unchanged.
