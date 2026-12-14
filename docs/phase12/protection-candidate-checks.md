# Candidate protection observations

`QM_Protection_Candidate_Checks` evaluates protection over a private
`QM_Owner_Candidate_Checks.Report`. It reads the exact coordinator work and measured candidate,
checks the four owner observations' subject, policy and validity, and independently captures
the complete native original/candidate inventory before and after the permission decision.
It opens the existing coordinator database read-only and never creates missing state.

`Protection.Decide_Observed` handles the preliminary-report sequencing boundary. The owner
observes preliminary acceptance before the complete qualification receipt can persist it.
Only previously absent preliminary identity/outcome fields may be attached to the measured
candidate for this read-only decision. Every other field must exactly match retained evidence,
and existing preliminary conclusions cannot be replaced. The ordinary `Decide` API continues
to evaluate only the retained candidate. Both paths use the same permission evaluator.

Operator grants bind the exact observed subject. A grant for the earlier candidate without
its preliminary report cannot authorize the enriched subject. Classification, required
actions, effective permission intersection, approval identity, content, policy, revocation
and time checks remain owned by `Quality_Manager.Protection`.

The private adapter emits only a `Protection_Evaluator` witness. Its request and evidence
digests use the existing protection contract consumed by qualified integration. Validity is
bounded by the original owner observations, required approval deadlines and 120 seconds;
inspection never refreshes earlier observations. Complete audit JSON retains the owner
observations and exact required approval references, refusing a payload over 64 MiB without
truncation. There is no model-supplied report decoder.

An absent, stale, substituted or unapproved report exposes no witness or decision. A passing
protection observation supplies no native permit, qualification, impact conclusion or task
completion. All seven independent predicates and live native authorization remain required.

Component tests use actual owner assessments, preliminary acceptance, source capture and
protection evaluation. Their coding agent and operator grants are explicitly simulated;
these tests do not establish real-model or production qualification. They check exact grants,
read-only replay, missing grants, policy substitution, failed source capture and executable-bit
drift. Core regressions additionally reject altered measured identities, incomplete reports
and old-subject approvals while preserving the stored candidate.
