# Atomic resource reservations

TASK-12D-10 adds `Quality_Manager.Storage.Capacity_Lease`. Use one durable
coordinator store for the host. A job digest identifies the work and plan.
The owner digest identifies a worker session. A new claim takes an absolute
UTC expiry and a zero fence. The output generation is usable only after
success. Do not start a worker without a live check of its exact fence.

Reservation evaluates the trusted observations under the coordinator
gate and database write transaction. It subtracts all other outstanding
claims before comparing the requested memory, scratch and CPU. All disk
charges share one conservative budget, even across volumes. All active
charges remain counted even when already reflected in observed usage.

Claims bind the deployment, canonical root, model identity, work class
and resource amounts. Replay of a live matching claim returns its fence
without increasing the charge. The persisted seal covers the coordinator,
job, generation, release state and framed payload. This checksum detects
corruption. Only the coordinator may write the database.

Expiry stops dispatch. It does not show that the process has stopped.
Keep the charge until independent reconciliation confirms quiescence.
Release requires the exact owner, expiry and generation. A repeat release
is harmless. A subsequent claim needs a new session or expiry and advances
the generation. A stale release cannot free that newer reservation.

The concurrency test gives two Ada tasks enough memory for only one claim.
After reopening the store it checks exact replay, rejects workspace and
owner substitution, and exercises release, replacement and stale fences.
No worker, external service or production scheduler is enabled by this API.
