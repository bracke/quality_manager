# Retiring an unexported observation before a bounded retry

A failed native invocation may retain editable workspace bytes without producing a completed execution or an
exportable candidate. Older Native reporting could incorrectly describe that state as successful, leaving a
coordinator observation active even after Native refused export. The observation remains historical evidence;
it cannot become the identity of another invocation.

The existing fenced `Storage.Advance_Candidate` transition from `Blocked` to `Queued` now retires only an exact,
unchanged, unexported observation. Candidate, manifest, request, candidate-source, assessment, preliminary,
qualification, integration and final-verification references must all remain absent. The accepted work payload,
publication, native identities, project owner and fencing epoch retain their existing checks. Exported evidence
cannot use this transition.

Retirement renames the protected active candidate record to an exact subject-addressed historical record and
retains its original evidence and event pointer. It commits the queued work and retirement event atomically.
No native workspace, accepted task, operation outcome, assessment, source binding or attempt record is changed.
Exact replay returns the original retirement result and cannot retire a later active observation.

`Storage.Read_Retired_Candidate` reads the exact original evidence by owning work and
`Candidates.Subject_Digest`, including after read-only reopening. Historical evidence grants no current
candidate authority. Independent qualification continues to require the active observation and every existing
gate. A later invocation receives a distinct active observation while the prior one remains independently
readable.

`Dispatch.Execute_Persisted` checks its durable next-attempt number against `Maximum_Attempts` after the existing
source, native readiness and project lease admission checks, before preparing any additional invocation. An
exhausted queued dispatch enters `Needs_Intervention` and preserves its latest counted attempt identity. Returning
work to `Queued` never resets the attempt budget. No production activation, candidate integration or rollback
authority is introduced.

The controlled AUnit regressions reproduce the previously active unexported observation and the extra invocation
beyond an exhausted budget before the repair. They cover fenced retirement, substitution and exported-subject
refusal, a distinct next observation, immutable old replay, read-only historical recovery, lease ownership and
preserved attempt counts. These fixtures are separate from genuine model-backed Phase 12 acceptance.

## Correction after independent rejection

An exported candidate has a separate correction path. Storage requires a fresh
independent rejection for the exact candidate or a failed enrolled audit output
check. It records a pending correction before requesting a native retry.
The native worker accepts only the matching generation and records feedback for
the next attempt. An interruption can replay that same request. Retirement keeps
the previous evidence and consumes the existing attempt budget. Exhaustion
requires intervention. Integration still requires its own authorization and
registered-source verification.
