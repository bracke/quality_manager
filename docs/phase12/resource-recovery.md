# Recovering deferred and cancelled admissions

TASK-12D-12 requires fresh scheduler claims. Replaying a live reservation
for the same worker returns no dispatch ticket, even when the owner,
expiry and requested capacity match. The storage API still permits
readback by its original owner outside dispatch.

1. Stop selection on the bounded queue and drain outstanding selectors.
   After restart, use the same coordinator database and worker limits.
2. Identify the original work, project key, resource class, session digest,
   UTC expiry and fence. An expiry alone cannot prove that a worker stopped.
3. Call `Recover_Admission` with an independent check of quiescence against
   the coordinator, job digest, owner, expiry and generation. A missing
   confirmation or thrown exception retains the charge.
4. Only already queued or durably cancelled work can release here. Resolve
   executing work first through its original owner and cancellation policy.
   The recovery call cannot authorize cancellation or rewrite a work state.
5. On success, queued work is reconstructed once from its durable priority.
   Cancelled work leaves both queues. No attempt, approval or budget record
   changes. Repeat reconciliation on interruption, then resume selection.
   Use a new worker session or expiry for a subsequent claim.

The restart test closes the original store, reconstructs the queue,
rejects duplicate dispatch and an incorrect fence, then reconciles twice.
The next claim advances the fence. After a durable cancellation and
reconciliation, the queue remains empty.
