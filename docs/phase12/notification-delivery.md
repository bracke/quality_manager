# Bounded notification delivery

TASK-12D-03 adds a durable attempt journal to the [inbox](notification-inbox.md).
The journal distinguishes local, desktop, SMTP and HTTPS channels. It grants
no authority to use a transport. An authorized worker must check policy
before dispatch and supply trusted UTC seconds.

1. Call `Quality_Manager.Storage.Inbox.Delivery.Claim` for the stored notice
   and selected channel. Only a successful caller with a new ticket may
   invoke the adapter. The coordinator commits the intent before returning.
2. Run the adapter outside the transaction. If the outcome is unknown,
   leave the intent outstanding. Reconcile against the original adapter
   evidence before recording a result. A timeout alone cannot prove that
   nothing was delivered.
3. Call `Finish` with that ticket, completion time, confirmed outcome and
   nonblank receipt of at most 4,096 bytes. The event retains a receipt
   digest and binds the outcome to the original intent. Identical replay
   is safe. A conflicting completion leaves the first result unchanged.

Each occurrence and channel has at most three attempts. A confirmed first
failure permits a retry after 60 seconds. A second failure requires 300
seconds. These are conservative defaults. Changing recipients or submitting
the same notification again does not restart this budget. A successful
delivery closes that channel. An unknown outcome blocks automatic retries
even after restart. Recovery of a lost ticket requires reconciliation.

The durable inbox AUnit case races two claims and checks unresolved
intents, both retry boundaries, duplicate completions, conflicting
receipts, restart and exhaustion. It performs no external delivery.
