# Sampling and conservative resource estimates

TASK-12D-09 uses `Quality_Manager.Resources.Native.Sample` on Linux.
Pass the validated sampling interval in seconds and an existing canonical
workspace. Sample outside the database transaction. A monotonic delay
separates the two readings. Changed affinity, missing per-CPU rows, stalled
or decreasing counters and inconsistent wall time invalidate the interval.
The denominator sums the first eight Linux CPU counters for usable CPUs.
Only idle time is free. I/O wait and steal count as busy, and guest time
is already included in the user and nice counters. Utilization rounds up.
Memory and disk take the lower available value across the two readings.

Attach the trusted model and session plans for agent work. Call
`Resources.Estimates.Evaluate` with the independently expected root and
execution digest, a bound on scratch growth, an upper bound on workers
and the current UTC second. Samples older than one sampling interval or
from the future require resampling. Missing capacity, missing demand,
overflow and shortages defer work. Invalid contracts and substitutions
are errors.

Memory demand includes the class allowance and the full attached plan.
Available memory and disk exclude the configured floors. CPU headroom
is the unused percentage below the ceiling multiplied by the number of
usable processors, rounded down. Interactive preference keeps at least
one processor free when an idle host would otherwise offer every CPU.

The estimate describes host capacity. It does not discover additional
container quotas. A caller subject to tighter limits must apply those
limits or defer when they are unknown. This API grants no reservation,
execution permission or production authority. Concurrent demand must
be accounted for during atomic reservation.
