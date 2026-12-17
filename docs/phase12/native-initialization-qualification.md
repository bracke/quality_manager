# Native workflow initialization qualification

TASK-12B-06 adds inspected, native-only initialization of an existing repository through the owning Model Runner
SDK. Qualification is pending. This record supplies no production activation or real-model acceptance credit.

The coordinator prepares an opaque `Quality_Manager.Native_Workflows.Plan`. Preparation requires the exact project
request and an independently selected operator policy, inspects the persistent native project identity first and
leaves both the project and coordinator database unchanged. Existing initialized projects require their actual native
identity. Partial, unreadable or substituted state refuses initialization.

The operator policy binds the project root, existing coordinator database identity, reviewed SDK helper executable,
two exact shipped template files, committed SDK revision and independent public key. It cannot authorize service
activation. Creation requires a separate Ed25519-signed `initialize-only` grant for the exact exported plan and policy,
with a bounded validity interval checked against the caller's clock. Default plans and absent policies grant nothing.

The helper calls the public Templates and Configurations APIs using the shipped generic and standard-development
templates. It refuses prepared scaffold writes. It records the exact operation and plan as SDK facts and obtains the
persistent project identity from the store. A source digest never substitutes for that identity or for the distinct
Ada Quality database UUID. Initialization neither creates native tasks nor invokes models, checks or services.

Application acquires a fenced project lease and journals immutable intent before invoking the owner. Every database
transaction finishes before process I/O. Recovery inspects current state and adopts only the exact persisted operation
and plan; foreign or partial state remains untouched. Existing workflows are inspected read-only. Cancellation retains
unfinished intent for later revalidation, without deleting another initializer's state.

The owning AUnit programme is `tests/native_workflow.gpr`. Its source was prepared before applying the implementation.
It uses real supported coordinator and native stores, actual independent fixture signatures, and a real SDK invocation
followed by a simulated lost local acknowledgement. Those recovery simulations do not supply production evidence.
The suites check missing authority, expired and substituted grants, changed producer inputs, identity mismatch,
lease conflict, cancellation before invocation, exact replay, retained native tasks and unchanged project sources.

The producer SDK ownership regression is separately qualified against the identical permanent concurrency test before
and after its repair. Consumer acceptance still requires its own strict builds, complete production coverage, applicable
proof and documentation checks, release checks and the native programme audit. Results must be recorded only after
those commands finish successfully.
