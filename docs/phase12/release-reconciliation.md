# Unattended release and restore checks

Build with `alr exec -- gprbuild -p -P tools/reconcile_release.gpr`. The reader uses a consistent,
immutable coordinator snapshot. It never dispatches, approves, repairs or integrates work.

## Release input

The deployment controller can start the quality-manager-reconcile@ service with the 64-character
release ID as its instance after publishing the snapshot and independent assessment. The template
expects /etc/quality-manager/releases/RELEASE_ID.env with the following protected inputs.

* SNAPSHOT and STORE_ID select the database and independently recorded coordinator identity.
* ASSESSMENT, SOURCE, POLICY and TOOLCHAIN come from the complete, current registered-source
  assessment. The controller checks freshness before submission and invalidates obsolete snapshots.
* BUNDLE_SHA256 pins the independent release export. RUN_ID selects the observation interval.
* KEY_SHA256 identifies the dedicated reconciliation public key. Keep the corresponding credential
  isolated from the coordinator, monitor and final report signer.

The tool replays the release references, matches each generation to its verified work, checks the
qualified candidate and final verification, and rejects duplicate remediation, execution or invocation
identities within the release. Any unresolved journal operation prevents publication. A successful
signed receipt binds the run, store identity digest, release and bundle. Each row gives the SHA-256
of global remediation, execution operation, native invocation, verification payload and encoded
candidate in that order. The service publishes once per release. It refuses to overwrite a prior result.

The unsigned diagnostic form uses the first nine arguments of the service command. For either form,
only exit zero indicates success. A receipt establishes consistency with the pinned snapshot. It does
not independently establish project eligibility, downstream success, interval membership or uniqueness
across releases. Reconcile those against independent observations before computing production totals.

## Recovery input

`qm_reconcile_release SNAPSHOT STORE_ID` reads the recovery journal and fails for pending operations.
Adding a third argument, RESTORED_SNAPSHOT, compares independent files from the same recovery point.
The comparison covers work, dispatch, attempts, journal, candidates and verification. It requires work
and terminal attempts, rejects duplicate execution identities or dispatch attempt numbers, and compares
the complete sets of record keys, state, generation, terminal flags and payload digests.

Use the comparison on quiescent snapshots before and after isolated replay. It cannot detect external
effects omitted from both databases. The twelve [recovery exercises](acceptance-tests.md) still require
actual failure injection, independent native observations and evidence of the specified outcomes.
