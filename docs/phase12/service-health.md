# Computing service health

TASK-12D-14 evaluates version 1 observations for a validated deployment
and the independently expected coordinator store. Supply UTC seconds
and trusted component results with SHA-256 evidence references. The
caller owns collection and authentication of the referenced evidence.
The evaluator checks format, identity and freshness.

A missing reference, future timestamp, unknown version or conflicting
identity rejects the snapshot. An explicit unknown observation is a
fault, as is a reading that reaches the unresponsive interval. Every
fault remains visible even when another condition takes precedence.

* State integrity faults make the service unsafe.
* Otherwise coordinator faults make it unavailable.
* Other faults degrade the service.
* Only a healthy service satisfies the health prerequisite for mutation.

Read-only assessment outside coordinator state depends on the assessment
reading. A model outage does not block it. Never write results through
suspect state. A successful evaluation means a valid report was produced.
It cannot authorize scheduling, deployment or any operational change.
