# Supervised maintenance preflight

## Live assessment and planning, 18 December 2026

This entry supersedes the earlier preflight notes. The user timer runs
in supervised mode. The installation label remains `local-observe`.
The monitor runs on a separate timer. Operator-signed requests require
independently checked observations for coordinator progress, state integrity,
assessment, local model, backup, inbox and capacity. Requests expire after
five minutes. The driver checks freshness at admission. Active bounded
owner calls refresh progress while the coordinator polls them.

The five registered native projects now use confined workspaces and qualified
integration. The verifier remains pinned to the original installed authority
by its full executable digest. The user timer cannot dispatch remediation
or authorize integration. Installation and assessment signatures do not
satisfy those separate gates.

* Ada Quality Summary run 1 lacked current coverage. Run 2 passed that
  prerequisite. Improve refused planning until the native policy was configured.
  A [single-use planning grant](supervised-planning-resumption.md) then
  reconciled the original work. Seven tasks reached `AWAITING_APPROVAL`.
* Ada Quality run 3 could not build the AUnit subcrate because staging missed
  its test-only tomllib pin. Ada Quality `a289b46` includes those pins in
  workspace staging and dependency inspection. All 71 AUnit groups and four
  snapshot tests passed. Coverage was 14,155 of 15,444 lines (91.65%).
* Improve run 4 encountered links in a previous ignored Model Runner build.
  The build was preserved outside the checkout. Both project roots then passed
  isolated staging. The owner operation reported terminal failure and no
  worker or lease. Signed reconciliation recorded the failure against run 4.
  Improve's 141 AUnit tests and three snapshot tests passed in isolation,
  covering 8,807 of 9,703 production lines (90.76%).
* Improve run 5 passed the coverage gate. The proof step timed out after
  selecting the full build. Ada Quality `2948d8d` discovers suffix-named
  proof projects. GNATprove completed all 437 checks on `improve_spark.gpr`.
* Quality Manager run 6 selected a generated project copy under `obj` for
  GNATdoc. That copy was absent from the isolated workspace. The coverage
  fingerprint also predates this documentation update. A new measurement
  and assessment are required before using this baseline.

Quality Manager `e873b1f` passed 78 AUnit tests, the owner and SDK checks,
the release checklist, GNATdoc and journal flow analysis. Its measured coverage
was 19,876 of 21,639 lines (91.85%). The fifth dedicated-drive backup was
`scheduled-1797620851` with manifest SHA-256
`8ac4e362ada3b34c663a474f159cda8bdd0eb691dea41a0b1dd789cecff93660`.
These observations confer no production qualification credit.

## Earlier setup

On 18 December 2026 the installed observe timer and three owner stores were present.
The timer's successful dry runs provide no production qualification credit. All five
project registrations were checked with the separately built Ada Quality scanner
from `a8daf97`. Quality Manager returned an assessment request. Ada Quality,
Ada Quality Summary, Improve and Model Runner refused dependency evidence.
The shared i18n checkout exceeded both original source fingerprint limits.

Ada Quality `f947bcc` increased streamed source fingerprint limits to 256 MiB
per file and 4 GiB per tree. Both exact boundaries passed and both one-byte
overruns were refused. All five registered projects returned assessment requests
with the separately installed `ada-quality-c5e6cd41d358`. The supervised bundle pins this
executable. The original observation bundle retains its initial scanner. An assessment request alone establishes no findings.

## Driver contract

`Quality_Manager.Maintenance.Supervised` is an Ada API for one operation.
The supervised timer calls this API for assessment and planning only.
Production configuration parsing continues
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

Actual assessments, independent health readings and supervised operation
authority are outstanding. The [qualification interval](production-qualification.md)
has not started.

## Supervised timer

Renderer v4 supplies `maintenance --supervised SHA256 --deployment-evidence PATH
--deployment-policy PATH` with the installed configuration. The pin hashes the
concatenated lowercase SHA-256 digests of the configuration, evidence and
policy bytes in that order. The service verifies the public key fingerprint
from the pinned policy. A supervised deployment requires a timer. Generic
maintenance remains dry by default, and the doctor reports the configured
ceiling separately from that default.

The service consumes one request from `STATE/supervision` per invocation.
The directory must already exist. An empty queue means the service is idle.
Malformed and unauthorized requests fail. Expired grants cannot start work.
When the exact signed request and signed observations match a terminal,
verified assessment cycle in the same coordinator database, the timer
acknowledges the completed cycle without dispatch. Keep the signed files
together for archival. All other expired requests fail.

The service waits up to 90 seconds for the final request while publishing
heartbeats. A signed intent also bounds this wait by its expiration.
Observation freshness, grant lifetime and capacity limits still apply.
Assessment start and recovery use the configured maintenance task deadline.
Allow enough time for builds, both test runs and the full release checker.
The optional Ada Quality policy key `release_timeout_seconds` controls the
release process separately. Installation and initialization grants confer
no assessment authority.

Build `tools/assessment_request.gpr` and run
`qm_assessment_request CONFIG DEPLOYMENT EVIDENCE QUALITY_UUID PROJECT_ROOT`.
The reader verifies the deployment, eligible registration and current
preferences before asking Ada Quality for its plan. Its first output line is
the request JSON. The second line, including its LF, is the exact unsigned
grant body. The five-minute validity window starts at export. Keep the two
lines together for review. Generating a draft never submits or signs work.

For an authorized job the operator provides `grant` and `grant.sig` using
the existing detached artifact signature format. An independent trusted
supervisor must provide signed `observations.json` and `observations.json.sig`
under the same pinned authority. Keep signing keys outside the service.
The closed observation object has these members.

| Members | Meaning |
| --- | --- |
| `schema_version`, `kind` | Integer 1 and `supervised-observations` |
| `job`, `root` | SHA-256 of exact grant bytes and canonical project path |
| `observed` | Unix seconds of the oldest observation used |
| `workers`, `scratch` | Positive worker count and required scratch bytes |
| `memory`, `disk`, `processors`, `cpu` | Available bytes, available volume bytes, usable processors and CPU load percent |
| `COORDINATOR`, `STATE_INTEGRITY`, `ASSESSMENT`, `MODEL`, `BACKUP`, `LOCAL_INBOX`, `CAPACITY` | Each has a lowercase SHA-256 reference to independent evidence |
| Each component name followed by `_state` | One of `available`, `failed` or `unknown` |

Publish the exact request as `request.json` last. The supervisor must refresh
measurements within the configured sampling window and account for planning
resources. The timer never derives success from missing observations.
The separate incident store is `STATE/supervisor.db`. Reconcile the outcome
before retiring a request. The service never deletes requests or grants.
A recorded operation cannot start a second assessment. Execution requests
are refused regardless of signature. The service does not collect or sign
its own health evidence.

## Installed assessment service, 18 December 2026

The approved user timer now points to the v4 release
`6438bd9e01a194423efb950cfa69f0d00ee3807c4a25743a8ad6d54f1c70f46e`.
The original release remains available. The installation retained the existing
deployment identity, owner databases and backup history. The deployment name
`local-observe` is a persistent identity. The mode is Supervised.

All five existing project records advanced to revision 2 with assessment and
planning permissions only. The first start and subsequent scheduled invocations
reported an empty queue. The read-only request tool generated reviewable
assessment drafts for all five registrations. No signed assessment request
or independent current health packet was submitted. No assessment, model work,
integration or production qualification credit is claimed.

## Service verification

Strict coordinator and tool builds passed. The normal coordinator suite passed
53 of 53 tests. All 78 AUnit tests passed with instrumented coordinator
objects. The production inventory covered 19,681 of 21,452 lines (91.74%),
including 138 of 138 in the new service driver. The release checklist,
owner candidate checks and GNATdoc passed. Journal flow analysis reported
zero errors and zero proof checks.

The signed fixture reached the project registration gate and refused an
unregistered project. Additional cases refused missing observations, changed
signed data, execution requests, wrong input pins and a supervised daemon.
This tests admission and failure handling. A real authorized assessment
with a fresh independent supervisor observation remains unverified.

## Earlier isolated verification

The CLI and test builds passed inside the 6 GiB launcher. All 78 AUnit
tests passed, including refusal of expired authority, a signed request against
observe settings and substitution of the signed source. Candidate scope, SDK
and owner checks passed with scripted agent activity. Recovery probes returned
the expected 2 and 6. GNATdoc generated the interface documentation.
Journal flow analysis reported no errors and zero proof checks.

Production coverage was 19,586 of 21,273 lines (92.06%). The new supervised
package covered 73 of 188 lines. The release checklist passed. No successful
live dispatch, resource admission or signed operating interval was tested.
