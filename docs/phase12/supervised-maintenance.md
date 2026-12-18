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

All five projects now have [verified native onboarding](workflow-operator.md).
The first backup attempt stopped during strict Git verification. Model Runner's
commit graph referenced missing objects. The underlying object check passed,
the derived graph was rebuilt with unchanged refs and full strict verification
passed. The scheduler reconciled the interrupted attempt before retrying.

The dedicated drive received recovery point `scheduled-1797594953`.
The scheduler verified publication and a fresh preview reported one retained
point. The manifest SHA-256 matched
`8ed7ac974ff2616e9f31b4a8e3c99a6c34d733db01a93e87c4762a6dd9e43eb3`.
This was a one-shot publication. Scheduled backup execution and a restore
exercise remain separate.

The signed deployment still pins the earlier scanner and runs dry checks.
Actual assessments, independent health readings and supervised operation
authority are outstanding. The [qualification interval](production-qualification.md)
has not started.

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
