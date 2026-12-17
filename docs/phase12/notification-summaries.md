# Periodic notification summaries

Use `Storage.Inbox.Summaries.Publish` after closing a reporting period.
Supply the complete batch of verified routine successes for the coordinator,
including their original occurrence keys, UTC timestamps and evidence.
The reporting owner supplies the cutoff and verifies completeness. The
publisher checks each observation and the period boundaries.

Daily periods start at UTC midnight. Weekly periods start at Monday UTC
midnight. Each period includes its start and excludes the next boundary.
Empty batches, open periods, actionable events and batches above 10,000
observations are refused. Split upstream collection by time without
publishing a partial batch.

The publisher groups identical observations by occurrence and orders
them by digest. It rejects conflicting timestamps or evidence. The event
records the frequency, period start, unique count and a digest over the
coordinator, period and ordered observations. It excludes raw evidence.
Retain the original observations with the reporting owner.

Replaying the complete batch after restart returns the same report. A
different batch for a published period conflicts with the original record.
Daily and weekly reports have independent keys. No scheduler or external
delivery is activated by this operation.
