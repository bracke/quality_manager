# Coordinator-owned snapshot quiescence, version 1

`Quality_Manager.Storage.Snapshots.Hold` opens an existing coordinator database
read-only, requires its exact persistent installation identity and schema, and
retains the same shared process lock honored by writable storage sessions.
Acquisition performs no creation, migration, recovery or operation invocation.
The noncopyable guard releases its descriptor on explicit idempotent release,
ordinary finalization and failed acquisition.

The complete bounded journal scan rejects unknown states, inconsistent terminal
markers, invoking or reconciling operations, and operations needing intervention.
The latter state is terminal for automatic recovery but does not prove that an
external outcome is settled. Prepared intents have not invoked external work;
committed and aborted operations are settled and may be captured. Exceeding the
journal scan bound refuses rather than treating truncated evidence as complete.

Descriptors expose installation identity, current schema, commit generation and
absolute carrier path. The opaque snapshot identity binds installation identity
and generation; it is not a content checksum. Closed guards return empty or zero
descriptors. No journal row, work item, budget, approval or failure state changes.

This owner contract excludes coordinator writers. Coordinated collection must
retain every required owner's guard throughout collection. The guard grants no
integration, restoration, activation or production qualification authority.

Four permanent AUnit groups use disposable owner state and actual separate probe
processes. They cover writer exclusion in both directions, independent readers,
descriptor lifecycle, missing/wrong identity, legacy schema and WAL refusal,
all durable operation phases, scan exhaustion and unsupported persisted states.
These synthetic operations provide no model, remediation or production credit.

The cross-owner AUnit suite compiles against the committed version-1 contracts
from Ada Quality, Improve, Model Runner and Ada Quality Summary. It retains all
four authoritative state holds simultaneously and loads the Summary DTO through
the assessment owner's actual guard. Summary owns no second database. Separate
writer processes are excluded for the full collection interval and can write
after finalization. A mismatched final identity and an already active assessment
writer both refuse acquisition, unwind earlier holds and preserve state bytes.

The integration fixture uses the public Model Runner framework project. Its
Summary dependency is a test-only library view that omits the unrelated `main`
entry point to avoid an Ada unit-name collision with the coordinator CLI.
Production source inventories and owner coverage requirements remain complete.
