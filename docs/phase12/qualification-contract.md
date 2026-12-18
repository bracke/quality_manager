# Frozen production qualification contract

TASK-12E-01 defines the [version 1 schema](../../schemas/production-qualification-v1.schema.json)
and its byte-level implementation in `Quality_Manager.Production`.
The [approved thresholds](production-qualification.md) require at least
five distinct eligible projects, thirty independently verified remediations,
seven scheduled operating days and 95% scheduled availability.

The five safety counters must remain zero. Every mandatory recovery
exercise must pass. No contract authorizes activation.

Construct the binding from independently reviewed full Git commits for
Ada Quality, Ada Quality Summary, Improve, Model Runner and Quality Manager.
Pin the deployment, policy and independent verifier by SHA-256. Reject
empty or zero identifiers. `Canonical` emits one JSON representation with
fixed field order, spacing and no trailing newline. `Validate` requires
that exact representation, its digest and independent expected bindings.
A schema-valid rewrite with different spacing cannot reuse the receipt.

The contract digest must accompany every stage. Changing a binding starts
a separate qualification series. Threshold approval alone supplies no
deployment, production observation, signing key or project authority.
