# Resuming supervised planning

A completed assessment can leave its work in `AWAITING_ASSESSMENT` when
Improve refuses planning. Resolve the cause and review the current source
and project policy before requesting another attempt.

Use `qm_assessment_request CONFIG DEPLOYMENT EVIDENCE QUALITY_UUID PROJECT_ROOT WORK GENERATION`
to export the request and its canonical grant. Obtain the exact work key
and generation from coordinator status. The export does not authorize dispatch.

The timer accepts the 18-field version 1 assessment request and a 20-field
version 1 request with action `resume-planning`, a lowercase SHA-256 `work`
key and a positive integer `generation`. The latter requires a fresh
`RESUME_PLANNING` grant and independently signed observations for its digest.
Both requests use the same project admission, health, resource and lease checks.
Neither authorizes executing generated tasks.

The coordinator requires one matching pending assessment, the exact measured
generation, its original queued cycle and a committed producer journal.
It inserts a unique event for the grant before resuming the original work.
A failed attempt needs a new signed grant. The existing producer receipt
must still match the request, source, assessment policy and toolchain.
Improve reconciles through the original planning journal. The coordinator
does not create another assessment or select a run by recency.

## Confirming a terminal producer failure

A history record marked interrupted can belong to a terminal failed operation.
Consult the producer's assessment-operation status for the original operation.
Never start a second run under that identity.

A request with an additional final `FAILED_RUN` argument exports a distinct
21-field `reconcile-failure` request. The signed subject binds the work,
generation and failed run. Dispatch requires the original executing work,
queued cycle, coordinator journal and persisted source, policy, toolchain
and producer bindings. The owner must report the same run in terminal
failed state with no worker or lease. A live or interrupted operation is refused.

Reconciliation records a single-use event, aborts the invocation and marks
the work failed. A new signed request can finish the work transition after
an interruption between those writes. This action neither calls the producer
to execute or recover nor invokes Improve. A new assessment requires a
separate signed grant and fresh health observations.

## Planning capacity

Model Runner assessment 7 contained 4,755 findings. Grouping by indicator,
rule and file with at most 50 findings per task gives an estimate of 922
groups before investigation tasks and deduplication. The approved ceiling
is 1,024 tasks per plan. Keep the 256 MiB per file and 1 GiB total limits
for working source fingerprints. Set these values in the deployment's
Improve configuration. Keep the repository defaults unchanged.

```toml
[quality]
maximum_source_file_bytes = 268435456
maximum_source_total_bytes = 1073741824

[planning]
maximum_tasks_per_plan = 1024
```

Merge the values into their existing sections. Preserve mandatory review
and the existing limits on findings and response bytes. The coordinator
rejects an empty plan or more than 1,024 tasks before saving any task.
Every accepted task still requires its own approval. A source tree larger
than the fingerprint limits remains blocked. Never omit authored files
based on a nested directory name.

For the shared Ada Quality deployment policy, set `process_timeout_seconds`
to 1800 and `maximum_output_bytes` to 8388608. Run 7 reached the 600-second
limit during compilation and tests. GNATdoc produced 4,387,705 bytes.
Retain the coverage threshold and all other quality checks. A policy change
requires fresh assessments before qualification. Never transfer an earlier
approval to a new source or policy fingerprint.

An assessment can finish while planning remains unresolved. A capacity
deferral before dispatch creates no assessment cycle. Check the original
worker and its reservation before retrying. Expired grants do not release
capacity reserved for an operation with an unknown outcome.

## Sampling during a long inspection

For a slow deployment inspection, publish the signed grant with a copy of the
unsigned request JSON named `intent.json` before starting the timer service.
The grant authenticates the canonical request. The intent permits inspection
only. Publish fresh signed observations and finally `request.json` with
the identical canonical subject. The service waits up to 15 seconds after
inspection for this final file. It checks the signature, deployment pin,
expiry, health and capacity before dispatch. Missing or mismatched evidence
refuses the job. Archive the intent with the consumed grant.
