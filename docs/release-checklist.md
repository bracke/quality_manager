# Release Stabilization Checklist

Run from a clean checkout on Linux with the pinned sibling repositories.

The project must contain a committed `quality-manager-release.json` artifact and proof-unit inventory. Start from
a pristine checkout with no untracked or ignored entries; qualification builds two private checkouts. Release
dry-run only reports preflight information from existing coordinator storage. Evidence produced before the local
check contract version 3 must be regenerated. Qualification attempt contract version 4
rejects earlier attempt records; create a release with a new configuration identity to regenerate them.
Qualification operation identities now include an authorized attempt number. Use
`release-retry ID TOKEN` after repairing a failed environment; do not change the
candidate generation just to retry its checks. Evidence exports use schema version 2.

- Confirm alr exec -- gnatls --version reports the validated GNAT 15.2 toolchain.
- Run QUALITY_MANAGER_WARNINGS_AS_ERRORS=true alr test.
- Run QUALITY_MANAGER_WARNINGS_AS_ERRORS=true alr build --validation -- -f.
- Measure production body coverage with the matching toolchain’s gcov; require
  at least 90%, without excluding failed or defensive paths.
- Run GNATprove on units carrying SPARK_Mode, then generate GNATdoc.
- Run quality-manager doctor against the actual pinned model_runner.
- Execute and archive one real multi-project maintenance cycle.
- Execute and archive one real campaign with frozen baselines.
- Execute and archive one exact-source release qualification and verify its
  exported evidence digest.
- Confirm qualification used two independently prepared clean workspaces,
  compared artifact manifests, and revalidated source/Git identity afterward.
- For applicable proof, archive the selected project, proof options, declared
  unit inventory, and fresh per-unit `.spark` JSON with discharged obligation counts.
- Generate the CycloneDX SBOM, sign the evidence and SBOM with the release key,
  and verify both detached signatures with the archived public key.
- Restore the coordinator database and optional `.fts` companion on an
  isolated host and complete the disaster-recovery drill.
- Exercise termination at each journal boundary and competing coordinator
  leases; confirm no duplicate upstream operation.
- Run slow qualification commands beyond the initial coordinator lease; confirm
  heartbeat renewal rejects competitors, and forced fencing loss cancels the command
  without launching subsequent operations. Recover candidate observation with both
  a durable assessment ID and an ambiguous invocation.
- Have a successful build add an undeclared Ada unit to a checkout; confirm source
  integrity fails. Declare an authorized generated unit and confirm artifact comparison covers it.
- Check that retrying an unchanged candidate preserves the original failed attempt,
  that assessment measurements name their origins, and that corrupt or missing
  remediation evidence prevents export. Exercise each inventory budget.
- Confirm manifests contain only source, schemas, documentation, completion,
  and license files; generated databases, reports, objects, and coverage data
  must remain absent.

Release is blocked if any item is missing. In particular, a passing build does
not replace the coverage threshold or the three real-system workflow records.
