# Unattended qualification reader

Build with `alr exec -- gprbuild -p -P tools/verify_qualification.gpr` at the Quality Manager root.
The resulting `tools/bin/qm_verify_qualification` is a one-shot reader for the
[signed report](qualification-reports.md). Its positional arguments follow the
order in `deploy/systemd/quality-manager-verify.service`.

The service and hourly timer are installation templates. Install the executable
at /usr/local/bin/qm_verify_qualification under deployment management. Give the
quality-manager-verifier account read access to a consistent published snapshot
outside home directories. Keep that account separate from the coordinator and
signer. It needs no signing secret, network or write access to evidence.

The deployment controller supplies /etc/quality-manager/verification.env as a
protected file with one NAME=value per line. Keep it outside producer control.
Use absolute paths and immutable publication directories. Publish the entire
snapshot before atomically updating the environment file.

| Variables | Source |
| --- | --- |
| STORE, LEDGER, PUBLIC_KEY, REPORT | Snapshot database, signed observations, public key and signed report. Include database companions and both .sig sidecars. |
| RUN_ID, CONTRACT_SHA256, DECISION_SHA256 | Independently retained run, frozen contract digest and final receipt digest |
| ADA_QUALITY, ADA_QUALITY_SUMMARY, IMPROVE, MODEL_RUNNER, QUALITY_MANAGER | Approved full Git commit IDs |
| DEPLOYMENT_SHA256, POLICY_SHA256, VERIFIER_SHA256 | Approved deployment manifest, policy and canonical verifier public key digests |

Never populate expected identities from submitted report fields. The reader
checks the contract fingerprint, replays the stored chain, compares the decision
receipt, authenticates the ledger, recomputes thresholds and verifies the exact
signed report. Only exit zero means verified for the printed run and decision.
Treat failures, timeouts and missing runs as unverified. No result authorizes activation.

This reader consumes the output of an independent evidence collector. That
collector still has to reconcile the [authoritative observations](qualification-metrics.md)
and sign them under its own authority. The hourly recheck does not add operating
days, create observations, approve changes or count a remediation twice.
