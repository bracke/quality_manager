# Supervised maintenance preflight

On 18 December 2026 the installed observe timer and three owner stores were present.
The timer's successful dry runs provide no production qualification credit. All five
project registrations were checked with the separately built Ada Quality scanner
from `a8daf97`. Quality Manager returned an assessment request. Ada Quality,
Ada Quality Summary, Improve and Model Runner refused dependency evidence.
The shared i18n checkout exceeded both original source fingerprint limits.

Ada Quality `f947bcc` increased streamed source fingerprint limits to 256 MiB
per file and 4 GiB per tree. Both exact boundaries passed and both one-byte
overruns were refused. All five registered projects returned assessment requests
with the separately installed `ada-quality-c5e6cd41d358`. The signed timer still
uses the original executable. An assessment request alone establishes no findings.

## Driver contract

`Quality_Manager.Maintenance.Supervised` is an Ada API for one operation.
It has no live CLI or timer binding. Production configuration parsing continues
to default to dry runs. A trusted driver must independently select the operator
public key and pin, global policy, deployment inspection, health evidence,
incident store and measured capacity inputs. Never take trust roots from
the operation request. Before enabling execution the driver must bind the actual
runner model and toolchain to the approved plan and account for planning resources.

The operator signs the exact bytes returned by `Document` for the intended
operation. An empty document means the request is invalid. The validity window
is at most one hour. The signature covers the deployment, coordinator, project,
onboarding revision, native identity and policy and source evidence. The driver
must supply a supervised configuration. Changing an observe configuration
invalidates its pinned digest and requires fresh inspection and approval.

* `Assess_And_Plan` checks the inventory and assessment plan, uses the signed
  document digest as the cycle identity and confines cycle reconciliation to
  that identity. Existing pending work requires separate reconciliation.
* `Execute_Approved` requires a specific queued work generation, model identity
  and matching retained source binding. The persisted dispatch API checks the
  published mapping and native evidence. This operation never approves integration.

Both operations check project preferences, health, coordinator ownership and
durable capacity. Reconcile uncertain external outcomes before releasing retained
reservations or retrying. Keep the installation grant separate from operation
authority. No live operator grant was created during testing.

## Remaining operational evidence

The portfolio still needs actual assessments, native onboarding, a coordinated
backup and current independent health readings. The dedicated backup directory
was empty at preflight. The [backup inventory](backup-inventory.md) needs all
registered native holds. [Workflow inspection](workflow-operator.md) verified and registered Model Runner
and Quality Manager. The other three plans require separate, signed
initialize-only grants. The
[qualification interval](production-qualification.md) has not started.

## Isolated verification

The CLI and test builds passed inside the 6 GiB launcher. All 78 AUnit
tests passed, including refusal of expired authority, a signed request against
observe settings and substitution of the signed source. Candidate scope, SDK
and owner checks passed with scripted agent activity. Recovery probes returned
the expected 2 and 6. GNATdoc generated the interface documentation.
Journal flow analysis reported no errors and zero proof checks.

Production coverage was 19,586 of 21,273 lines (92.06%). The new supervised
package covered 73 of 188 lines. The release checklist passed. No successful
live dispatch, resource admission or signed operating interval was tested.
