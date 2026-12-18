# Resource-bounded scheduling

TASK-12D-11 adds a bounded mode to the existing coordinator queue.
Initialize and configure a single host queue with a stable store and
worker limits, then call `Require_Capacity` before selecting work.
Use `Admit` with a unique session digest and expiry. The resolver
receives the selected work, project and class outside the queue lock.
It supplies trusted demand, policy and observations for those identities.
Agent jobs require agent plans. Integration uses the proof allowance.
Assessments may request the proof allowance for proof work.

The original priority, assessment and agent limits, single integration
slot and project exclusion apply before capacity reservation. A shortfall
returns the selection to its original position by priority and age.
One pass considers up to 256 distinct pending items. Contract errors stop
selection. A stop request during sampling returns the slot. A stop after
reservation also attempts exact release. Failed cleanup requires
reconciliation. Never dispatch on a failed result.

Unreserved dequeue, completion and deferral cannot operate on this queue.
Only dispatch after success and separate policy and project checks.
Retain the admission until confirmed worker completion and call `Finish`.
Do not reset, reconfigure or shut down an active queue. A lost session
requires reconciliation of durable leases before resuming.

Legacy queues remain available to existing nonproduction workflows.
This contract does not activate a production cycle or service.
