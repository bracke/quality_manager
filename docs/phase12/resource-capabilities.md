# Resource capabilities

TASK-12D-08 exposes a typed observation boundary in
`Quality_Manager.Resources.Native`. Build the native units with Model Runner,
Hostkit and Quality Manager as in `tests/native_workflow.gpr`. The basic
`Resources` types have no inference dependency.

`Observe` requires a canonical directory and samples available host bytes
using Model Runner's platform API. Hostkit supplies the volume's available
bytes and the process affinity mask. A known read-only filesystem offers
zero writable bytes. An unavailable value remains unknown. The processor
count does not establish utilization. Neither utilization nor a model
estimate is supplied by the initial host observation.

For model work, `Attach` requires matching expected and producer digests
over the model and execution settings. The caller must obtain the plans
and producer digest together from a trusted owner. The adapter checks both
plans with Model Runner's finalizers, rejects changed totals and checks
overflow. The conservative estimate includes both resident totals and
the model's mapped bytes. The SDK keeps ownership of model planning.
No inference session or device test is needed for this boundary.

The qualification uses Model Runner `3d7b4d35` and sibling Hostkit
`c614f134` via the native project search path. The standalone Quality
Manager Alire lock pins Hostkit `2fb21889`. The native gate records the
actual sibling inventory. Revalidate before changing that source set.

These observations alone do not authorize any work. The scheduler still
needs current sampling, effective limits, estimates, reservations and
policy checks. Missing data must defer the affected work.
