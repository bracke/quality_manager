# TASK-064 assessment capacity

Build from Quality Manager with `alr exec -- gprbuild -P tools/assessment_capacity.gpr`
inside the Phase 12 launcher with the sibling projects staged. Invoke the installed
tool on the host for real project measurements.

```
tools/bin/qm_assessment_capacity CONFIG DEPLOYMENT ROOT SCRATCH_BYTES WORKERS
```

Supply the production configuration, matching deployment identity, canonical
absolute project directory and two positive decimal quantities. The tool
samples over the configured interval and checks the configuration digest
again before evaluating one assessment. The caller must independently verify
the digest against the installed policy.

Success returns zero. Capacity refusal produces JSON with `RESOURCE_LIMIT`
and a nonzero exit. Treat all nonzero exits as refusals, including cases with
no JSON. Memory and disk are bytes, CPU is load in percent, processors reflect
process affinity, interval is seconds and observed is Unix time in seconds.
The tool neither reserves resources nor signs evidence.

## Host checks on 18 December 2026

All five projects (Ada Quality, Ada Quality Summary, Improve, Model Runner
and Quality Manager) passed sequential 10-second samples with two workers
and a hypothetical 6 GiB disk demand per assessment. Available memory ranged
from 23.7 to 24.6 GiB, project storage was about 408 GiB, CPU load was
2–4 percent and 16 processors were usable. These historical figures cannot
admit a job. Measure actual demand and refresh the sample at dispatch.
The private build tmpfs has a separate limit. Concurrent jobs, planning and
model inference require their own accounting.

The strict build and all five native workflow tests passed. Isolated CLI
checks accepted a fitting estimate and refused missing arguments, a deployment
mismatch, zero scratch, a missing root and excessive disk demand.
