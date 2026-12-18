# Health, scheduling and incident delivery

TASK-12D-16 integrates the health evaluator with bounded queues and the
local incident journal. Configure the coordinator queue, require capacity
and call `Apply_Health` before the first selection and at every sampling
interval. Use a single trusted supervisor and an independent writable
alert store. Pass the exact coordinator probe and all other owner readings.

Admission closes before validation or incident delivery. A valid healthy
snapshot can open it only until the oldest observation reaches the
unresponsive threshold. After a fault, every observation must postdate
the incident. Manual resume cannot override this check. Do not initialize
a replacement queue for active work. Reapply health before recovering it.

A model outage leaves independent assessment available outside the
mutating scheduler. An integrity fault blocks new selections and lease
cleanup. Retain active fences until safe reconciliation. The gate cannot
interrupt already executing external effects. Workers still require
their own current authorization and pre-mutation checks.

The supervisor publishes actionable integrity or availability incidents
to its own local inbox. Occurrence identity binds the fault evidence,
so exact retries do not duplicate incidents. A missing or unwritable
alert store leaves admission closed. No external transport is selected.
