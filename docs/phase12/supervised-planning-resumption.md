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
