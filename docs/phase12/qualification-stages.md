# Immutable qualification stages

TASK-12E-03 adds Quality_Manager.Storage.Stages. Supply the frozen binding and a
nonzero 64-character lowercase hex run identity. Append Baseline with the contract
fingerprint as predecessor. Continue through Supervised, Authorized, Operation,
Recovery, Corrections and Decision with the previous receipt digest. Each entry
contains 1 to 65,536 bytes of evidence. A stage name confers no authority.

The production-stage-v1 header contains run, stage, contract fingerprint and
previous digest separated and terminated by colons. A fixed 64-byte lowercase
SHA-256 string precedes the exact evidence. The receipt digest covers all bytes.
The reserved production-stage namespace binds one position per run and stage.
The existing serialized blob transaction writes the terminal event and all chunks
together. Repeated writes must match exactly. Resolve replays the chain from
baseline and returns original evidence only after every link validates. Retain
the expected receipt digest independently and check it before relying on a read.
An external verifier must authenticate the content and its operational origin.

Tests cover missing predecessors, replay, changed bytes, bounds, read-only restart
and substituted contract. All 78 AUnit cases passed with 19,346 of 20,898 production
lines covered. These fixtures carry no production credit.
