# Unattended coordinator observation collection

Build at the Quality Manager root with `alr exec -- gprbuild -p -P tools/collect_monitor.gpr`.
The daily service and timer in deploy/systemd invoke the binary for the previous complete UTC day.
The three-argument diagnostic form takes the monitor UID, command digest and run ID. It writes no files.
For a shorter journal retention window, pass `--last-hour` in place of the run ID. This reads the
previous complete UTC hour and reports its 60 minute slots to the journal. Only the daily form can sign.
Diagnostic success means that at least one sample matched the expected monitor. Check the failed and
missing counters separately. The hourly diagnostic never establishes a qualified interval.

The optional user units in deploy/systemd/user run the hourly diagnostic at two minutes past each hour.
The installed service pins the executable by its hash suffix and the invocation by the command digest.
Regenerate both pins from the deployment specification whenever the release or invocation changes.
Set `QM_MONITOR_JOURNAL=1` on the monitor user service when journald captures stdout.
The monitor flushes its reading and waits for that exact line under its systemd invocation
ID before exiting. This keeps the process identity available to journald. A failed
readback fails the service. Direct probes leave the setting unset. The independent
collector still validates the recorded executable, command, timestamp and identity.

## Deployment inputs

The collector runs separately from the monitored account. Give it read access to that account's local
journal and a dedicated collection key through systemd credentials. Keep the installation and final
qualification signing keys outside this service. The deployment controller supplies protected
/etc/quality-manager/collection.env with one NAME=value per line.

* MONITOR_UID is the decimal Linux user ID of the monitored service.
* COMMAND_SHA256 is the SHA-256 of the approved absolute monitor executable path, LF and exact command
  line with arguments separated by spaces and no final LF. Pin it from the deployment specification.
  This identifies the invocation. Deployment inspection must separately authenticate executable bytes.
* RUN_ID is the independently assigned 64-character lowercase hexadecimal run identity.
* MONITOR_KEY_SHA256 pins the canonical public file for the collector's own signing key.

Provision the binary and key paths shown in quality-manager-collect.service. The credential file uses
the Quality Manager release key format. A collector has access only to its own signing identity.
The timer collects at 00:05 UTC. Missing entire days stay missing after longer outages.

## Evidence interpretation

The first line records coordinator-monitor-v1, UTC epoch day, UID, command digest and run.
The next line contains exactly 1,440 UTC slots in chronological order. Each following line contains
the journal timestamp in microseconds, classification and either boot ID, invocation ID and monitor
message, or a digest of a rejected journal row. The collector reads 24 bounded hourly windows.
A failed query, output overflow or invalid timestamp fails the collection.

* R indicates a responsive monitor reading no more than ten seconds old.
* I indicates successful idle supervision only.
* F indicates failure or an unmatched identity or message. It overrides other readings in that minute.
* ? indicates no observation. A responsive sample takes precedence over idle in the same minute.

A day with no matching responsive or idle sample fails. Publication creates a fresh file and signature
and verifies the pair against the pinned key. Ignore incomplete pairs. A re-run cannot replace the pair.
Verify the signature, run and source pins before consuming observations. Restrict accepted times to the
approved run interval. The local user journal alone cannot attest host integrity or all service components.

The [qualification reader](automated-verification.md) expects a separately reconciled ledger. These
observations cover coordinator health only. They do not establish the scheduled interval, other health
checks, remediation outcomes, recovery exercises, safety or permission to activate.
