# Dependency-aware portfolio scheduling

TASK-12C-07 adds `Storage.Portfolio.Scheduling` to the Ada portfolio SDK.
Use one existing scheduler per coordinator. The caller remains responsible
for eligibility, policy checks and cancellation. The scheduler selects
the highest priority available work using its configured worker limits
and normal age and identity tie breakers.

For queued jobs use `Scheduling.Take_Next`. It reads the durable work
and the retained graph for the exact assessment database. It includes
the producer's registered contexts, their direct and indirect consumers,
and registered upstream inputs of those consumers and the producer.
Each participating project contributes one canonical project execution
resource. The coordinator acquires these exclusive leases in sorted
order in one write transaction. Overlap rolls back the whole claim.
A blocked job returns to the queue with its original priority and age.
Each call considers up to 256 selections and skips jobs already blocked
during that call. Missing work, an unsupported graph or stale inputs
stop selection. Refresh stale work or graph evidence before retrying.

After acquisition, the SDK rechecks the registry, source inventories,
work and fences. No registry or model operation runs inside the lease
transaction. Pass the aliased reservation to `Dispatch.Execute_Persisted`
as `Reserved`, with the same work and owner and an expiry covered by
every lease. The dispatch path checks the reservation before preparing
execution and again before invocation. It preserves the project fence.
The existing unreserved entry point remains available for legacy callers.

For a retained candidate in Candidate_Verifying, `Scheduling.Reserve`
takes a fresh set after any earlier leases have been released or expired.
Use `Scheduling.Resource` and `Scheduling.Fence` for the qualification
request. Pass the reservation to `Downstream.Qualify`. The version 2
impact report binds every lease generation. Loss of any lease, release,
expiry or a later graph blocks use of the report. Earlier unfenced
portfolio reports need requalification. Legacy stores without a graph
keep their existing independent Impact contract.

Keep the group through all dependent checks. Release it using
`Scheduling.Release` and call `Scheduler.Complete` for the queued slot.
Release checks all owners and generations atomically, including after
graph changes. A crashed holder leaves leases in the coordinator until
expiry. A new claim advances generations. External writers outside the
coordinator still require source revalidation. No scheduler operation
authorizes integration or activates a service.
