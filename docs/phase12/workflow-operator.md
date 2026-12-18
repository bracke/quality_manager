# Native workflow operator commands

Build `tools/workflow_plan.gpr` under the Quality Manager Alire environment.
The command uses the existing coordinator and native SDK contracts. It does
not sign, start maintenance, publish source code or authorize remediation.
Use absolute canonical paths. Keep policy, plan and approval files private
outside the project. Select the policy independently of the project request.

| Command arguments after `qm_workflow_plan` | Effect |
| --- | --- |
| `prepare REQUEST POLICY` | Inspect the real project, print the plan JSON and leave native state unchanged. |
| `check PLAN POLICY` | Reload the plan and validate the policy, request, helper and template bindings. Print the canonical plan digest. |
| `apply PLAN POLICY GRANT` | Verify exact initialization authority using the host clock, then journal and reconcile through the native owner. An existing-state plan only reinspects the workflow. |
| `register REQUEST POLICY CONFIG DEPLOYMENT EVIDENCE QUALITY_UUID PROJECT_ROOT` | Inspect the deployment and discover the project through Ada Quality. Prepare a fresh inspection and save the existing native identity through the coordinator. Repeated registration preserves preferences. |

The separate `supervise-assessments` operation takes the same arguments as
`register`, followed by the expected current revision. It requires a supervised
deployment and a verified existing project in Observe. It advances the mode
while retaining the effective Observe restrictions, including denial of
execution, publication and integration. A stale revision fails.

The initial registration uses the production mode ceiling and the built-in
maximum permission policy. The registration API defaults to Observe or a
lower configured ceiling. It grants no execution or integration permission.

## Initial creation

For a missing project, review the project root, coordinator identity, public
key pin, helper and both template hashes in the proposed policy. Compare the
chosen policy to the exported plan. The operator must independently approve
each exact plan. Never reuse installation authority or sign an unreviewed
plan. The protected policy caps the validity interval at 1,800 seconds in
this installation.

For the local installation use the project prefix under
`~/.config/quality-manager/workflows/`. The request, policy and plan suffixes
are `.request.json`, `.policy.json` and `.plan.json`. Check the plan digest
with `qm_workflow_plan check`. Use the policy file's raw SHA-256 digest.
The authorization has exactly these fields, with real Unix seconds and digests
substituted before signing.

```json
{
  "schema_version": 1,
  "kind": "native-workflow-authorization",
  "purpose": "initialize-only",
  "plan_sha256": "<canonical plan digest>",
  "policy_sha256": "<exact policy digest>",
  "issued_at": 0,
  "expires_at": 0
}
```

The operator signs the reviewed file using `quality-manager release-sign GRANT PRIVATE_KEY`.
Keep the detached `.sig` beside the file and verify with
`quality-manager release-verify GRANT PUBLIC_KEY`. Pass the grant path to
`apply` before expiry. After initialization, make a distinct request carrying
the owner-issued project identity. Preserve the original request for recovery.
Use the new request with `register`. Do not remove a partial workflow or reset
the coordinator to retry an interrupted application.

## Verification on 18 December 2026

The strict tool build and all five native workflow tests passed in the
isolated launcher. The driver rejected incorrect arguments, missing policy
and missing production configuration. All five real plans reloaded successfully.
Model Runner and Quality Manager registered using deployment inspection and
eligible discovery. Repeating both registrations left the coordinator database
byte-identical. Ada Quality, Ada Quality Summary and Improve refused missing
grants without creating native state. After explicit operator authorization, each
plan was freshly prepared, compared with the export, signed for initialization
only and verified before application. The owner created all three workflows.
Fresh existing-state requests captured their native identities. All three
registrations succeeded through the deployment and discovery checks.
These grants confer no maintenance, execution or integration authority.
