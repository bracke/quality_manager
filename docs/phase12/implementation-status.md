# Phase 12 implementation status

This record distinguishes implemented behaviour, verified acceptance, committed producer contracts and operational
evidence. The absence of a code gap never substitutes for the absence of production evidence.

## Native programme checkpoint, 18 December 2026

The original 94 registered tasks now have 63 completions and 31 candidates.
The table below supersedes the pending native statuses in the earlier notes.
It records native completion only. The production interval has not begun.

| Programme | Native identities | Completion evidence |
| --- | --- | --- |
| 12.0 | TASK-001 to TASK-003 | VER-000002, VER-000003, VER-000016 |
| 12A-01 to 12A-05 | TASK-004 to TASK-008 | VER-000018, VER-000021, VER-000024, VER-000027, VER-000030 |
| 12A-06 to 12A-10 | TASK-009 to TASK-013 | VER-000034, VER-000037, VER-000040, VER-000043, VER-000046 |
| 12A-11 to 12A-16 | TASK-014 to TASK-019 | VER-000049, VER-000052, VER-000055, VER-000058, VER-000061, VER-000064 |
| 12B-01 to 12B-07 | TASK-020 to TASK-026 | VER-000067, VER-000070, VER-000073, VER-000076, VER-000079, VER-000082, VER-000085 |
| 12B-08 | TASK-027 | VER-000088, independent recheck VER-000089 |
| 12B-09 | TASK-028 | VER-000091, independent recheck VER-000092 |
| 12B-10 | TASK-029 | VER-000097, independent recheck VER-000098 |
| 12B-11 | TASK-030 | VER-000103, independent recheck VER-000104 |
| 12B-12 | TASK-031 | VER-000109, independent recheck VER-000110 |
| 12B-13 | TASK-032 | VER-000115, independent recheck VER-000116 |
| 12C-01 | TASK-033 | VER-000094, independent recheck VER-000095 |
| 12C-02 | TASK-034 | VER-000100, independent recheck VER-000101 |
| 12C-03 | TASK-035 | VER-000106, independent recheck VER-000107 |
| 12C-04 | TASK-036 | VER-000112, independent recheck VER-000113 |
| 12C-05 | TASK-037 | VER-000119, independent recheck VER-000120 |
| 12C-06 | TASK-038 | VER-000122, independent recheck VER-000123 |
| 12C-07 | TASK-039 | VER-000125, independent recheck VER-000126 |
| 12C-08 | TASK-040 | VER-000128, independent recheck VER-000129 |
| 12C-09 | TASK-041 | VER-000131, independent recheck VER-000132 |
| 12D-01 | TASK-042 | VER-000134, independent recheck VER-000135 |
| 12D-02 | TASK-043 | VER-000137, independent recheck VER-000138 |
| 12D-03 | TASK-044 | VER-000140, independent recheck VER-000141 |
| 12D-04 | TASK-045 | VER-000143, independent recheck VER-000144 |
| 12D-05 | TASK-046 | VER-000146, independent recheck VER-000147 |
| 12D-06 | TASK-047 | VER-000149, independent recheck VER-000150 |
| 12D-07 | TASK-048 | VER-000152, independent recheck VER-000153 |
| 12D-08 | TASK-049 | VER-000155, independent recheck VER-000156 |
| 12D-09 | TASK-050 | VER-000158, independent recheck VER-000159 |
| 12D-10 | TASK-051 | VER-000161, independent recheck VER-000162 |
| 12D-11 | TASK-052 | VER-000164, independent recheck VER-000165 |
| 12D-12 | TASK-053 | VER-000167, independent recheck VER-000168 |
| 12D-13 | TASK-054 | VER-000170, independent recheck VER-000171 |
| 12D-14 | TASK-055 | VER-000173, independent recheck VER-000174 |
| 12D-15 | TASK-056 | VER-000176, independent recheck VER-000177 |
| 12D-16 | TASK-057 | VER-000179, independent recheck VER-000180 |
| 12D-17 | TASK-058 | VER-000182, independent recheck VER-000183 |
| 12E-01 | TASK-059 | VER-000185, independent recheck VER-000186 |
| 12E-02 | TASK-060 | VER-000188, independent recheck VER-000189 |
| 12E-03 | TASK-061 | VER-000191, independent recheck VER-000192 |
| 12E-04 | TASK-062 | VER-000194, independent recheck VER-000195 |
| 12E-05 | TASK-063 | VER-000197, independent recheck VER-000198 |

The [snapshot audit](native-snapshot-receipts.md) used controller `4eb0605`
and model invocation `INV-000030` on generation 1. The controller verified the
five qualified implementations and the native result `RES-03A739BB10BB4206`.
The original receipt stays attached to the task. The independent recheck
passed on the same generation. The captured audit SHA-256 is
`8c7602147a4bb3a11d59199a98fb84703eef4263c9dcf8f61b76fdd83430ba3d`.

The model's statement about excluding every process from a guarded tree
overstates the lock guarantee. The [owner contract](../storage-snapshot-quiescence.md)
excludes writers using the supported owner APIs. Files outside that protocol
need separate integrity checks. All holds must overlap for the full collection
interval. A failed acquisition unwinds earlier holds.

The [inventory controller](inventory-receipts.md) at `1af0078` was built
with GNAT 15.2.1 at `-O1` inside Model Runner's `tools/phase12-run`.
The installed binary matched the disposable admission test binary at
SHA-256 `2b368fa487645a2d234f73cb97415a6051c8b9bf2edbcbef8fab79a47d19bcf4`.
The fixture admitted both tasks and refused completion without captured
model work. The document checks refused altered fractions and changed
coverage evidence. Neither live task changed unrelated task histories.

The [backup inventory](backup-inventory.md) at Quality Manager `dba68a0`
covered 16,369 of 17,672 production lines across 64 units. Generation 1
used `INV-000031` and returned `RES-E9AE88F59C93134C`. The captured
[backup audit](backup-inventory-audit.md) has SHA-256
`d715a9c19ee935f4b7f894ec07d99b36d2290007bf0bf9ff632865a6b8a641b8`.

Two claims in the captured prose need correction. Collection acquires
the cooperative holds before copying and retains them throughout both
scans. An inventory alone cannot serve as a recovery point. The UUID
identifies the mounted filesystem. The configured private directory
was absent and the mount root allowed writes by other users. Neither
the tests nor the audit wrote to that drive.

The [dependency inventory](../../../ada_quality/docs/dependency-inventory.md)
at Ada Quality `9f343b3` covered 14,716 of 16,148 production lines across
67 units. The installed Ada Quality lock omitted `hostkit` and was
correctly refused. An isolated solve supplied nine local sources and one
tool. The installed lock was left unchanged. Generation 1 used `INV-000032`
and returned `RES-7EB9D07C837D9A24`. The captured
[dependency audit](dependency-inventory-audit.md) has SHA-256
`c7a732b238516f8980e02a8ad8522dc24265aa8d9e5c29d39fb72c0e8a3f2d32`.

The measured fraction counts executable production lines. Test code is
excluded. The controller checks the Ada sources under `src` and requires
the qualified revision in the owner's history. The reader uses the
archive hash in the solved lock. It does not download archives or
verify installed archive bytes. These limits supersede broader claims
in the captured dependency audit.

### Publication and graph persistence

The [publication and graph APIs](portfolio-publication.md) at `3c69c5c`
passed strict builds and measured 16,772 of 18,102 production lines
across 66 units (92.65%). The coordinator passed 47/47 cases, storage
4/4, cross-owner contracts 6/6 and workflow 3/3. Native candidate,
scope, owner checks and the release checklist passed. GNATprove analyzed
the four journal entities with zero checks generated. GNATdoc generated
the three requested API pages with dependency diagnostics.

The installed controller at `9d9286a` matched the isolated binary at
SHA-256 `049d767427934ff37c0a2f5d3b17808fadaaad7b3ff00872fd650d2772c5f6ab`.
The fixture admitted both tasks and rejected altered coverage and
completion without captured model work. Both live tasks retained seven
gates. Existing authored files and unrelated task records retained their
pre-run digests.

* [Publication](publication-inventory-audit.md) ran in generation 1
  with `INV-000033`, result `RES-5576B1F542297305` and audit SHA-256
  `c321496cc1fe9fd4f74584cb5c5dfa4c90d56c50518d05fda04b6447f64e8541`.
* [Graph persistence](graph-inventory-audit.md) ran in generation 1
  with `INV-000034`, result `RES-FF42D08C43DA2CDA` and audit SHA-256
  `186148f82d4dd3921d443400f2b32abe189408c448fddd698bac6620c2fa7567`.

Publication used isolated fixtures only. No physical recovery point,
scheduled backup, restore or production activation was attempted.

### Backup scheduling and dependency queries

The [scheduler and graph algorithms](backup-schedule-and-graph-queries.md)
at `ff53b73` passed strict builds. Atomic GCOV at `-O1` measured 17,240
of 18,601 production lines across 67 units (92.68%). The coordinator
passed 47/47 cases, storage 4/4, cross-owner contracts 7/7, workflow
3/3 and native registration 5/5. Candidate, scope, owner and release
checks passed. GNATprove analyzed all four journal entities with no
checks generated. GNATdoc produced API pages with dependency diagnostics.

Repeated concurrency testing exposed intermittent conflicts between
readers of the same upstream dependency evidence. Serializing captures
before owner reads fixed the failures. The same concurrent replay case
passed three consecutive runs and subsequent final checks.

Controller `cf3029c` matched the isolated executable at SHA-256
`afeb0963bde599cd15ba5c967c4b7a2ba608e6509c54c29887df6c2cb4129ce8`. The disposable
fixture accepted both tasks and rejected altered coverage and missing
captured work. Both live runs passed all seven gates in generation 1.
Existing authored files and unrelated task histories retained their
pre-run digests.

* [Scheduling](schedule-inventory-audit.md) used `INV-000035`, result
  `RES-B7816881F6DA02B0` and audit SHA-256
  `84694b22e1c223d5827e92b3a94cfb6f02172c5afd6f747d520bba98df595995`.
* [Algorithms](algorithms-inventory-audit.md) used `INV-000036`, result
  `RES-5336584F6359C434` and audit SHA-256
  `87a56db0cacd88fde465118e80ac54ac0470b49b18e6845786375a4156987ddc`.

Scheduling and pruning ran on disposable fixtures only. No timer was
enabled, no backup drive writes occurred and production remains inactive.

### Restore staging and dependency evidence

The [SDK changes](restore-and-invalidation.md) at `d302d83` covered
17,427 of 18,863 production lines (92.39% rounded). Strict builds passed,
as did 47 coordinator, four storage, seven cross-owner, three workflow
and five native registration tests. An early staging run reported changed
inputs. The failure did not recur in the final repeated runs. Candidate,
scope, owner and release checks passed. GNATdoc generated API pages with
dependency diagnostics. GNATprove analyzed the journal with zero checks.

Controller `6f5fea5` matched the isolated executable at SHA-256
`e856e5818084fef41dd6b702ac31d62c57f7c4a86cd64623f6aa1658e1fa9d6f`.
Disposable admission retained seven gates and refused altered coverage,
incorrect proof digests and absent model results. Both local audits
completed in generation 1. Existing authored files and unrelated task
records retained their pre-run digests.

* [Restore staging](restore-inventory-audit.md) used `INV-000037`,
  result `RES-235B97E228481330` and audit SHA-256
  `a47cc88d6641bba31815ea4ce219acb7c009f861f6b44c6000c26f0cf83f6b80`.
* [Invalidation](invalidation-inventory-audit.md) used `INV-000038`,
  result `RES-07E4CB20387491C1` and audit SHA-256
  `c35c851a4a9b38b227e7540403a9b66cfca6e9d2518bfc840aff1133551a454d`.

The restore fixture used disposable data. No live restore, production
activation or backup drive write occurred. The source manifest identifies
the implementation. Each restore point has its own manifest. The 64-generation
limit is an implementation bound. Tests exercised four graph generations.

### Recovery drill and candidate overlays

All 13 Phase 12B tasks are complete. The [observation drill and overlay
adapter](observation-drill-and-overlays.md) at `f17f58d` covered 17,504
of 18,940 production lines across 68 units. Strict builds and all 67
AUnit cases passed. The owner fixture also passed with an actual native
candidate export from a scripted agent. The release checklist passed.
GNATdoc generated API pages with dependency diagnostics. GNATprove
analyzed four journal entities and generated no proof checks.

Controller `a34f468` matched the isolated executable at SHA-256
`877f500e4b5aa2056ff7d4cb024d17bd99379254ad0f95273d412b0e2b166256`.
Both tasks retained seven gates. Disposable checks refused changed
coverage, wrong proof digests, a changed service audit and absent work.
Existing authored files and unrelated task records retained their digests.

* [Observation and recovery](drill-inventory-audit.md) used generation 1,
  `INV-000039`, result `RES-1BDE737065E81471` and audit SHA-256
  `80ba1fac1a22f14d085f475f78a8dbf7b6e1eadb5c55eb5d43223493945e0ffd`.
  Discovery used the CLI. Assessment used the typed owner API with the
  pinned compiler after a CLI request attempted toolchain provisioning.
  Replay retained the original operation and exactly one run.
* [Candidate overlays](overlay-inventory-audit.md) used generation 2,
  `INV-000041`, result `RES-050756CD40ACD154` and audit SHA-256
  `b78208aa8e7a6263ef9f8036397f79f70c5b9a13f4b53e96b89822b1daea144f`.
  `INV-000040` failed `VER-000118` because the audit omitted the required
  SHA-256 wording. Native task revision and acceptance preserved that
  history and the execution policy. The retry added the missing explanation.

The adapter supports relative local sibling pins with unchanged manifests.
The drill used disposable storage. No live restore, dedicated drive write,
service deployment or production activation occurred.

### Mandatory downstream consumers

[Qualification](downstream-qualification.md) at `d4a954c` covered 17,688
of 19,141 production lines (92.40%). Both private consumer builds passed.
The fixture refused missing, rejected, mismatched, unsupported, duplicate
and expired observations. The stored report survived restart. A later
graph blocked candidate advancement. The first run exceeded the test
witness lifetime. The rerun used a 15-minute fixture lifetime and retained
the expired case. GCOV replaced an obsolete counter for the changed test
driver outside the production inventory.

Controller `5d7a689` matched the isolated executable at SHA-256
`87ce5dd72c1361cf0bf2b33baa772cfb2040db5640003662dd5e841d11b2911d`.
The [audit](downstream-inventory-audit.md) passed all seven gates in
generation 1 with invocation `INV-000042`, result `RES-22D3F443D92975A2`
and audit SHA-256
`63ceba480712dca87965ceddd8fa14720311ba4d706e9cf573dbc33b49b75409`.
Existing authored files and unrelated task histories retained their
digests. The fixture simulated the other gates. The audit grants no
production authority.

### Dependency-aware portfolio scheduling

[Scheduling](portfolio-scheduling.md) at `841f743` covered 17,898 of
19,376 production lines (92.37%). The 47 coordinator, four storage,
nine cross-owner, three workflow and five native registration tests
passed. Two competing workers admitted one overlapping job. Independent
work proceeded while blocked work retained its priority. The scripted
dispatch kept the lease generation. Reopening the coordinator preserved
exclusion. Reacquiring a lease did not revive the old report.

Controller `0bd6e1a` matched the isolated executable at SHA-256
`361a41a0c8aa56b50ba50a68d79060eb184aa0d15a4edc3039598b15f5d2aae0`.
The [audit](scheduling-inventory-audit.md) passed all seven gates in
generation 1 with invocation `INV-000043`, result `RES-788B6CCFFD835E63`
and audit SHA-256
`67f780170a4b56e07ff86cf828e9b59dbc7cf14ec0d3774f9c2ac5a6e3e7057a`.
Existing authored files and unrelated task histories retained their
digests. The portfolio SDK requires participating workers to use the
reservation. External writers still need source revalidation. Production
remains inactive.

### Dependency state and candidate impact

[Dependency reporting](dependency-reports.md) at `31a49bb` covered 18,121
of 19,606 production lines (92.42%). The 47 coordinator, four storage,
ten cross-owner, three workflow and five native registration tests passed.
The CLI pair ran against an isolated registry. Historical generations
remained readable. The candidate fixture verified both consumers and
refused substituted identities, an incorrect receipt and expired authority
after lease release. Only refresh writes a graph.

Controller `c1fcbd2` matched the isolated executable at SHA-256
`e70032ec5a698f0a5a30bba0aaef4bfb67e6ae6db4f19f924198a70c475b2b43`.
The [audit](reports-inventory-audit.md) passed all seven gates in
generation 1 with invocation `INV-000044`, result `RES-79D20EC5F9C03B80`
and audit SHA-256
`5f1655c09979e266922acaa76061bada3a4577a9d62a0ea26ac013c0912eea9c`.
Existing authored files and unrelated task histories retained their
digests. The reporting CLI was built and tested in isolation. Only the
audit controller was installed. Production remains inactive.

### Dependency orchestration

[Orchestration qualification](dependency-orchestration.md) at `b845752`
covered 18,116 of 19,606 Quality Manager production lines (92.40%).
All 47 coordinator, four storage, eleven cross-owner, three workflow
and five registration tests passed. The owner fixture rejected a size
regression and a stale lease during the second consumer check. The new
holder's receipt survived restart. Ada Quality Summary retained the baseline.
The upstream measurements were reused after checking the source inventories
and retained evidence. GNATprove generated zero journal checks. GNATdoc
produced API pages with dependency diagnostics. The release checklist passed.

Controller `35e9851` matched the isolated executable at SHA-256
`993d4cfe4fb4461c803b5a1e9660f692c6b66de302b85f4fc2b5683eb408a8e0`.
It checked all eight prerequisites. The [audit](orchestration-inventory-audit.md)
passed all seven gates in generation 1 with invocation `INV-000045`,
result `RES-00083AB7BB8B5713` and audit SHA-256
`d1859dd82b8b58374889515166e9a5ec25af0f68c23190a583e5b08bfd65a774`.
Existing authored files and unrelated task histories retained their
digests during the audit. Only the controller was installed. No service
activation or backup drive changes occurred.

### Notification identities and severity

[Notification contracts](notification-identities.md) at `04b4c2b` define
eight event classes. Routine successes feed periodic summaries. A retry
retains its occurrence ID and must match the independent evidence digest.
All 71 AUnit tests and the owner fixture passed. The release checker passed.
Quality Manager covered 18,152 of 19,643 production lines (92.40%).
GCOV counted 36 of 37 notification lines. It marked the expression
function `Actionable` uncovered despite assertions for all event classes.

Controller `161005b` matched the isolated executable at SHA-256
`c5b837d071d393ce9fbf8afb2847be6b46d0c66b63b711444dd6d85a56baf95a`.
It checked both TASK-020 and TASK-032. The [audit](notification-inventory-audit.md)
passed all seven gates in generation 1 with invocation `INV-000046`,
result `RES-E2CB8F0259D1818B` and audit SHA-256
`c5b402e6df3cec2519bba8bcdaf5943b686a9c984d3bc3cdedbe51c809345645`.
Existing authored files and unrelated task histories retained their
digests during the audit. Only the controller was installed. No notices
were sent. TASK-12D-02 covers inbox persistence.

### Durable notification inbox

[Durable notification inbox](notification-inbox.md) at `ccbe531` covered 18257 of 19754 production lines (92.42%).
All 72 AUnit tests passed. Concurrent retries retained one occurrence.\nRead-only restart preserved both messages and their evidence. No notifications were sent.

Controller `e6cbf72` matched the isolated executable at SHA-256
`135663917aabdfc5a0df435120becdae95acd1de6a16b29b333bad0bb98b6ff4`.
The [audit](inbox-inventory-audit.md) passed all seven gates in generation 1
with invocation `INV-000047`, result `RES-DB3FB7CE820E66AB` and SHA-256
`605336643d930214d7f031f3a309d89589a02b1503f929a300a2e597ee5f448e`.
Unrelated task records and existing authored files retained their digests during the audit.

### Bounded notification delivery

[Bounded notification delivery](notification-delivery.md) at `1708c5d` covered 18348 of 19851 production lines (92.43%).
All 72 AUnit tests passed. The 75-unit figure covers Quality Manager as a whole.
The delivery unit covered 89 of 95 lines. No external service was contacted.

Controller `17f9daf` matched the isolated executable at SHA-256
`6d2f55439f9e19b7ba002c90edf8e431c2368aa5fe040a8ed323d14bad5ce39a`.
The [audit](delivery-inventory-audit.md) passed all seven gates in generation 1
with invocation `INV-000048`, result `RES-C9E1E5E20D6B176E` and SHA-256
`4fb75c7b59121692a178e3034fecdbbb57726dfef81698d1c0c3e873af561760`.
Unrelated task records and existing authored files retained their digests during the audit.

### Local notification delivery

[Local notification delivery](notification-local.md) at `90ac636` covered 18378 of 19881 production lines (92.44%).
All eleven actionable classes passed offline publication and 72 AUnit tests passed.
The deployment digest case passed separately and in the full rerun after fixture builds stopped.

Controller `90a7bc3` matched the isolated executable at SHA-256
`da2a2cd269f7348dade6cfc6803dc9caa22da1708f4854cd9deb31a10d2a1d3d`.
The [audit](local-inventory-audit.md) passed all seven gates in generation 1
with invocation `INV-000049`, result `RES-9321A5B737B7AD34` and SHA-256
`02abe4e148c9528dcc44573ef210e1228ed4ad1cab4a123c85bab750692cdd07`.
Unrelated task records and existing authored files retained their digests during the audit.

### Optional notification transports

[Optional notification transports](notification-transports.md) at `6a8f231` covered 18439 of 19945 production lines (92.45%).
All 72 AUnit tests passed. An isolated driver exercised three channel contracts.
Live delivery still requires an authorized deployment driver and independent policy verifier.

Controller `4212edf` matched the isolated executable at SHA-256
`1decc7ecdaa12558187f0142a1deda95b69b48716a104b2613b3fbe449032e43`.
The [audit](transport-inventory-audit.md) passed all seven gates in generation 1
with invocation `INV-000050`, result `RES-D52BF0BD615DBE10` and SHA-256
`594a208d24630cadbf6ea4a19e3ce65cb8881d60cd50ed565457e0442c7be1ab`.
Unrelated task records and existing authored files retained their digests during the audit.

### Periodic success summaries

[Periodic success summaries](notification-summaries.md) at `8c29d60` covered 18476 of 19983 production lines (92.46%).
Reordered observations replayed after restart without duplicating either period.
The reporting owner supplies the complete closed batch. No scheduling was enabled.

Controller `f43d23b` matched the isolated executable at SHA-256
`279ffbe4f3f858b686ecabef0868fd52877411d99c37888e3450ed6931b2394e`.
The [audit](summary-inventory-audit.md) passed all seven gates in generation 1
with invocation `INV-000051`, result `RES-1FE27E01BEB87075` and SHA-256
`e0ff5451a65fc1eb467a511144e114d8bed5c55a7e2f8483b7ce3c5c920dbbc4`.
Unrelated task records and existing authored files retained their digests during the audit.

### Notification controls

[Notification controls](notification-controls.md) at `e439a07` covered 18567 of 20075 production lines (92.49%).
All 72 AUnit tests passed. Exact acknowledgement survived restart, preserved the
original observation and created neither approvals nor remediation work.

Controller `29f9861` matched the isolated executable at SHA-256
`a24f4005cdff8cdc5ce8bce1b17ef6df4fadc1bc236f592bcba5c8edbaf14ae3`.
The [audit](controls-inventory-audit.md) passed all seven gates in generation 1
with invocation `INV-000052`, result `RES-FF7B7BC5D9AA9D46` and SHA-256
`110f02a323a49659e1f90847d9e23fd9a9de7d70779ea90afed4251e7ba994bd`.
Unrelated task records and existing authored files retained their digests during the audit.

### Host and model resource capabilities

[Resource capabilities](resource-capabilities.md) at `9eea9ce` passed 73 AUnit tests and covered
18625/20136 production lines (92.49%). Controller `7437bd5` matched the isolated executable
`ffc294e24d2d71c10ba06c3bec09223f75cd9c0ef1ed34bafac6ffcfb28cb437`.
The [audit](capability-inventory-audit.md) passed all seven gates in generation 1
with INV-000053, RES-6BFEC1DA89877FCA and SHA-256
`583986fcdb8c5401351349918b44d9b26425cfc5675f54119e1216adf305b0ee`.
Unrelated task records and existing authored files retained their digests.
No scheduling or production authority was granted.

### Conservative capacity estimates

[Conservative capacity estimates](resource-estimates.md) at `0174da1` covered 18739/20245 (92.56%) production lines.
All 74 AUnit tests passed. Missing or stale capacity defers work.
The estimate grants no lease or production authority.
Controller `e7c17a7` matched the isolated executable
`930f8c6e39f67e4a77352ab89084df5ac6de290f8062b89432d1ac1290faca7e`.
The [audit](estimate-inventory-audit.md) passed all seven gates in generation 1
with INV-000054, RES-26FD68004CE40709 and SHA-256
`601d54bf9c088c0b10ae65be3e3e23b25d74a878732c220ee17085b87b75d30e`.

### Atomic resource reservations

[Atomic resource reservations](resource-reservations.md) at `8a3f11f` covered 18875/20393 (92.56%) production lines.
All 75 AUnit tests passed after an inbox fixture rerun. Two simultaneous claims
for one available slot produced one durable fence. Restart preserved ownership.
Controller `e7ba0e0` matched the isolated executable
`ee3054e85920bf7b751b2c2afb14c608a21cd1dcca4ebdb7adbab7ed44d79177`.
The [audit](reservation-inventory-audit.md) passed all seven gates in generation 1
with INV-000055, RES-1ACDECC142066223 and SHA-256
`336d1d05255e5f9a7b89071b0392af9d2b711c677819d2cfae08f76404b27554`.

### Resource-bounded scheduler admission

[Resource-bounded scheduler admission](resource-admission.md) at `c3ed915` covered 18937/20464 (92.54%) production lines.
All 76 AUnit tests passed. Bounded selection preserved worker limits and priority.
Production scheduling remains inactive.
Controller `ac7b797` matched the isolated executable
`f6af037a6d63a03b7d262fb039ef14cc6d137e544fb8f2d9e2b72a4b054aafd9`.
The [audit](admission-inventory-audit.md) passed all seven gates in generation 1
with INV-000056, RES-C4C79CFDBB345C1E and SHA-256
`21587189928ca4d606d25042f0c531605108fc8ef9230205388d9b56b7f84a0d`.

### Deferred and cancelled work recovery

[Deferred and cancelled work recovery](resource-recovery.md) at `9d38b38` covered 18965/20495 (92.53%) production lines.
All 76 AUnit tests passed. Repeated reconciliation preserved one pending item.
Cancelled work remained absent after restart reconstruction.
Controller `fdfa81d` matched the isolated executable
`ffe8fd480875cc7f751902f6a86cce932c0e04b36e591516b99ccca1ebd392b0`.
The [audit](deferral-inventory-audit.md) passed all seven gates in generation 1
with INV-000057, RES-3BFCE4A11F51D3C3 and SHA-256
`597eeea784d72e63693e1f75525faebd610e3494d9f53ec06d127e2796f97de1`.

### Inspecting resource decisions

[Inspecting resource decisions](resource-explanations.md) at `7654b6b` covered 19091/20630 (92.54%) production lines.
All 76 AUnit tests passed. The read-only command inspected the decision and
released reservation together after reopening the coordinator.
Controller `1454708` matched the isolated executable
`6dee601fbc56d78da2bd39e87fe134522a24413280c42bba94b5c84218c36ee6`.
The [audit](explanation-inventory-audit.md) passed all seven gates in generation 1
with INV-000058, RES-B5944CBCC86A9025 and SHA-256
`2a662e2103cb399c64ed3f6397f038d500fafb75c8b4cba29785b259ab6f23e2`.

### Service health decisions

[Service health decisions](service-health.md) at `5d71a4f` covered 19119/20659 (92.55%) production lines.
All 77 AUnit tests passed. Model failure left independent assessment available.
Integrity failure prevented the health prerequisite for autonomous mutation.
Controller `b5414dc` matched the isolated executable
`5104d3a289566c2a3232f42d68eaa3f5df94e436101dc5e0c02254d0d12b2ebc`.
The [audit](health-inventory-audit.md) passed all seven gates in generation 1
with INV-000059, RES-1D5F1C383F67E42D and SHA-256
`94165995706fa40a2f38849a9ec88a28ecdbe2d0c15bb19d2babe63674b51435`.

### Independent coordinator supervision

[Independent coordinator supervision](independent-supervisor.md) at `e4b33e4` covered 19156/20697 (92.55%) production lines.
All 77 AUnit tests passed. A fresh heartbeat did not hide an exited child.
The supervisor probe has no activation or restart authority.
Controller `8e5100c` matched the isolated executable
`e66ef1fd6b96a87ff7a0d912be2e2b262aff27a2192d189be87a18d8ddcffb75`.
The [audit](supervisor-inventory-audit.md) passed all seven gates in generation 1
with INV-000060, RES-FABB7880A5ECF085 and SHA-256
`9d1e43e11516c204b877b40cd6122d03bbd55f56ecfa3b6e4d6ec7bbea563cee`.

### Health-gated scheduling

[Health-gated scheduling](health-admission.md) at `399f9ec` covered 19193/20741 (92.54%) production lines.
All 77 AUnit tests passed. A separate local inbox preserved the incidents.
Manual resume could not override a health failure.
Controller `0048bf1` matched the isolated executable
`b1ea775f5f951c7ce7370b1fed9b8f163da119f896c1b6913730ea9ec42834b6`.
The [audit](gating-inventory-audit.md) passed all seven gates in generation 1
with INV-000061, RES-7978FE7BC154D4CD and SHA-256
`7e974aa3d8ddfe75b74ae63cdc5e441cc2e9f4a50f664b23f736802a17b5b44d`.

### Operational supervision qualification

[Operational supervision qualification](supervision-qualification.md) at `c1be4ef` covered 19193/20741 (92.54%) production lines.
All 77 AUnit tests passed. All sixteen prerequisite audits were verified.
This completes Phase 12D without production or activation credit.
Controller `d3cd542` matched the isolated executable
`a40e01cb97bca6c940d4ba8d892a9be0ad76edca1c01cca1e40dbec698558806`.
The [audit](supervision-inventory-audit.md) passed all seven gates in generation 1
with INV-000062, RES-0D4D71516BD6E012 and SHA-256
`210209bfdbc73f5e8bc12e3e027bddb2e79bc706f91faa9f29d38ecedb97b452`.

### Production qualification contract

[Production qualification contract](qualification-contract.md) at `4da4bd6` covered 19229/20777 (92.55%) production lines.
All 78 AUnit tests passed. The contract binds all five revisions and the approved
thresholds. No production observations or authority were inferred.
Controller `e8cd93b` matched the isolated executable
`4c834cc53ce0f968c7aa89d23a40f42ed8b5bbd0781b3ff828ae32f0224bb16d`.
The [audit](contract-inventory-audit.md) passed all seven gates in generation 1
with INV-000063, RES-860F61A4F1F2FA0F and SHA-256
`e84ef3c4412c2e2a93d1a039c085fd8471ab0891f812a85a60bbc4232f81cf7c`.

### Qualification workflow coordination

[Qualification workflow coordination](qualification-workflows.md) at `d055b51` covered 19292/20843 (92.56%) production lines.
All 78 AUnit tests passed. Read-only coordination followed existing campaign work and resolved
release execution and verification evidence. Changed policy was refused. No operational credit.
Controller `c99b016` matched the isolated executable
`38c3c3ff710ce9fac9acf637bddfb877dfc66c76e9b838b4fb1633b03ccfd5ae`.
The [audit](workflow-inventory-audit.md) passed all seven gates in generation 1
with INV-000064, RES-79DD095A276C4AC2 and SHA-256
`de0b309684627e3437bf0d0eaaee27d01d7398eec7210c4a7705ad7344e14262`.

### Immutable qualification stages

[Immutable qualification stages](qualification-stages.md) at `fdb49af` covered 19346/20898 (92.57%) production lines.
All 78 AUnit tests passed. The full chain survived a read-only restart.
Replay substitution and unbound stages were refused. No operational credit.
Controller `e24f92b` matched the isolated executable
`038b34b8c58e58a92c9173301010693f71cd2726eecde100cbedcd6f9c83cdd5`.
The [audit](stages-inventory-audit.md) passed all seven gates in generation 1
with INV-000065, RES-5F2D6CAB33EE537F and SHA-256
`6a2559a76ef2ad7b79acc85dcb276f8613c1d430affff288933181287f733b60`.

### Authoritative qualification metrics

[Authoritative qualification metrics](qualification-metrics.md) at `c645911` covered 19446/21001 (92.60%) production lines.
All 78 AUnit tests passed. Signed ledger tests covered the exact availability boundary,
replay, manual totals and changed authority. Temporary keys have no production authority.
Controller `1cb6e91` matched the isolated executable
`9c762a0e9939838bf3552bb984727f0569913aee95f489ea77643fc3324fbc6b`.
The [audit](metrics-inventory-audit.md) passed all seven gates in generation 1
with INV-000066, RES-3DCA291B56C3A42D and SHA-256
`7d6de9002a6acd38091aace7d4f0c823d153e25b603d764155546209ec007811`.

### Signed qualification reports

[Signed qualification reports](qualification-reports.md) at `912c08a` covered 19503/21061 (92.60%) production lines.
All 78 AUnit tests passed. The verifier rejected even a validly signed substitute report.
No production service or private operating key was used.
Controller `6fb010b` matched the isolated executable
`872945651dbccfc171b00593dbaa4116c51203fd921cb26a3ba9a8c95a9015ef`.
The [audit](signatures-inventory-audit.md) passed all seven gates in generation 1
with INV-000067, RES-DB55B0BA6421E4B0 and SHA-256
`d70d5f35db30c6e571ecbfd482a047311507d26fd7208a9d6ac1d6dc1f05c63b`.

### Production baseline preflight, TASK-064 pending

Later inspection on 18 December supersedes the initial absence recorded below.
The three owner stores and observe timer now exist. Five projects are registered.
The [supervised maintenance preflight](supervised-maintenance.md) records the current
onboarding and backup results and remaining assessment blockers. No baseline is qualified.

#### Initial inspection

Read-only inspection of local-observe found the observe configuration and no deployment root or
coordinator, Ada Quality or Improve stores at its configured paths. The isolated production doctor
without an independent evidence document refused readiness with exit 1. The repository legacy
databases and test identities cannot establish the configured production portfolio.

The configured read-only native evidence helper was built and installed locally after usage and
missing-project refusals (2 and 6) with no project creation. Installed SHA-256 was
`1f7b38139487f820ac90844d2b379173dba082ec74c7e03a9ca474f0af95c7a7`.
An independently approved deployment and [inspection evidence](deployment-inspection.md) are
needed to establish the store identities, verify the tools and discover eligible projects.
No service was activated. The observation interval remains unstarted. All 30 following tasks
depend on this baseline directly or transitively.

## Earlier qualification notes

| Task | State | Evidence / next action |
| --- | --- | --- |
| prerequisite review corrections | committed | 6134fed8a975c4d06b36f967de884eb44487320f; prior validation in source-review-remediation.md |
| TASK-1200-01 | complete | five exact revisions/version probes/schemas and eight programme documents committed in 530d1e2; TASK-001 completed through native gates on VER-000002 |
| TASK-1200-02 | complete | 545c31720088f2b156439bdb8ce094489a62006c; 94 programme tasks and 19 requirements; three acceptance cases pass; TASK-002 completed through native gates on VER-000003 |
| TASK-1200-03 | complete | TASK-003 completed through all seven native gates on VER-000016, with no completion waiver; the default Qwen4 model published baseline-audit.md and the harness captured its real change; all five exact producer revisions and 33 artifacts are frozen by baseline-proof.json and baseline-evidence.sha256; coverage is QM 90.09%, AQ 90.96%, AQS 96.62%, Improve 91.31%, MR 90.02% |
| TASK-12A-01 | owner implementation validated; native receipt pending | AQ 444db18801f22ac7f36df6340e16eb6fd7cb3a29 implements the request domain and all seven required lifecycle states; strict build, 61/61 AUnit cases, 12,386/13,616 production lines (90.96%), API documentation and the independent release check pass on the clean committed tree; durable execution remains unavailable |
| TASK-12A-02 | qualified owner contract integrated; native receipt pending | AQ main fast-forwarded to 0ef5f1f7ebfbb6e1601c3bd73db827cbe454aa35 after baseline completion; atomic registered-source preparation, exact replay, schema-7 migration and legacy ownership protection retain the qualified strict build, 63/63 tests, 12,789/14,022 production lines (91.20%), documentation and independent release evidence; Summary freshly passes strict compilation and 75/75 compatibility tests against it; the unrelated CLI workspace is preserved |
| TASK-12A-03 | qualified owner contract integrated; native receipt pending | AQ main fast-forwarded to 33803a1bf452269d6de8f8572a7e57bd4ec656ad; schema-8 migration, redundant journal heads, typed workers, producer-clock leases, fenced recovery/renewal and atomic terminal publication reuse the existing assessor outside transactions; strict builds, 64/64 tests, complete 13,586/14,854 production lines (91.46%) and the independent release checker pass on its clean committed qualification checkout; Summary freshly passes strict compilation and 75/75 compatibility cases; heartbeat, post-commit response loss, alias compatibility, migration rollback and missing-tail corruption are covered; see assessment-execution-qualification.md |
| TASK-12A-04 | qualified owner contract integrated; native receipt pending | AQ main fast-forwarded to 71ac77c0114fe0947b30c2cc6615151ace643de6; strict six-action CLI, complete immutable requests, unsigned fence encoding and four shipped schemas pass strict builds, 66/66 AUnit groups, complete 13,915/15,194 production lines (91.58%) and the independent release checker; Summary passes strict compilation and 75/75 compatibility cases; new API documentation has zero warnings and the owner source scan declares no SPARK; see assessment-cli-qualification.md |
| TASK-12A-05 | qualified owner implementation committed; native receipt pending | QM 3538cd97070abf42755911f6b266712dd2d12849 consumes AQ 71ac77c through the durable CLI; schema-2 request chunks and caller contexts commit atomically, migration requires explicit writable opt-in, and recovery retains original operation/run/work/cycle identities; 28/28 tests, complete 9,886/10,968 production lines (90.13%), validation build, applicable proof, GNATdoc, release checks and 5/5 native adapter acceptance groups pass; real producer CLI replay and source snapshots are retained; see durable-assessment-consumer-qualification.md |
| TASK-12A-06 | qualified owner implementation committed; native receipt pending | MR efe5dd86f706007d71b662d7fe6d2b61a6a32a5d passes strict builds, 1,224/1,224 tests, 35,118 repository checks, all 227,688 conformance sequences, 79,875 fixture tensors, fuzzing and the independent aggregate self-test; complete exact-source coverage is 152,305/169,227 (90.00%); permanent candidate receipts survive actual maintenance and workspace abandonment; a bounded genuine default-Qwen4 retry passes the independent seven-boundary grader and exact replay; rejected evidence is preserved; see native-candidate-export-qualification.md |
| TASK-12A-07 | qualified owner contract integrated; native receipt pending | AQ main fast-forwarded to 2cb2c57a9e2b376454975e0ca4b4d92519c20e53; immutable native resolution and staging reuse the existing fenced assessor with inherited bindings; strict compilation, 67/67 tests, complete independently repeated 14,447/15,821 production lines (91.31%) and the independent release check pass; unchanged Summary passes strict compilation and 75/75 tests; genuine default-model export and exact replay pass independent checks, while its eight nonpassing quality indicators remain failures; see candidate-assessment-qualification.md |
| TASK-12A-08 | qualified owner contracts integrated; native receipt pending | AQ main 7f33114fa88f7070176d912d85239744ad5b5f59 and Summary main d7cc6e7f7f8dcdb88bfe14308cbbde50c8c328ec retain full immutable candidate provenance and separate candidate classification from registered reports; strict builds, 67/67 and 76/76 tests, complete independent coverage 14,474/15,851 (91.31%) and 3,360/3,477 (96.63%), documentation, 67-check Summary proof and both release checks pass; passing candidate evidence cannot change registered failure; see candidate-reporting-qualification.md |
| TASK-12A-09 | qualified owner contract committed; native receipt pending | Improve 4db56761ed76139368bb8f9857a24ec585d0f387 implements coordinated read-only preliminary verification with exact plan/task/native execution/manifest/request binding and retained existing policy vetoes; the complete Phase 9 gate passes 138/138 tests, native runtime checks, documentation, 437 proof/flow checks and independent complete 9,042/9,940 production lines (90.96%); genuine default-Qwen4 acceptance, exact replay, seven-boundary grading and nine substitution refusals preserve all original, database and native files; clean pin-free publication remains blocked by unavailable SDK releases; see candidate-verification-qualification.md |
| TASK-12A-10 | qualified owner implementation committed; native receipt pending | QM b647b9d0043164ba2f4b208874eb7cb0dc617ec8 persists fenced candidate lifecycle evidence and integration recovery in schema 3; 29/29 AUnit groups, complete 10,474/11,626 production lines (90.09%), forced strict validation, journal flow, documentation baseline comparison, release checklist and 5/5 native adapter groups pass; AQ and native source domains remain independently bound; protected-scope/qualification producers and complete native authorization consumption remain downstream; see candidate-lifecycle-qualification.md |
| TASK-12A-11 | qualified owner implementation committed; native receipt pending | QM 31c20bd62f7a7dbfdc3e618d73705030bb8cfad7 adds exact protected-resource decisions and separate durable permissions; 30/30 AUnit groups, 5/5 native adapter groups, complete 10,722/11,871 production lines (90.32%), forced strict validation, journal flow, unchanged documentation/source-audit baseline and release checklist pass; source inventories require trusted independent owner adapters and decisions grant no integration authority; see protected-resource-qualification.md |
| TASK-12A-12 | qualified owner implementation committed; native receipt pending | QM 5db197b60a21ce1dc4d5460593b8da8623b8fccd requires all seven independently bound predicates and atomically retains complete qualification; generic writes cannot forge receipts and lifecycle guards require full evidence; 31/31 AUnit groups, complete 11,105/12,271 production lines (90.50%), forced strict validation, journal flow, unchanged documentation/source-audit baseline and release checklist pass; actual owner adapters and integration authority remain A13/A14; see complete-candidate-qualification-receipt.md |
| TASK-12A-13 | qualified owner contract integrated; native receipt pending | MR main fast-forwarded to 116b7d2352f50824ab1ce8c41ebf33bc41e1956d; strict builds, 1,228/1,228 suites, 35,311 repository checks, all 227,688 numerical sequences, fixture sensitivity, fuzzing and the independent full release checklist pass; complete exact-source coverage is 147,836/164,260 (90.001%); pinned independent authority, exact native/evidence/fence/expiry binding, opaque permits and immutable replay prevent legacy bypass and preserve later edits; real-default Qwen4 legacy regression and fresh frozen CPU campaign pass; see qualified-native-integration-qualification.md |
| TASK-12A-14 | qualified owner implementation committed; native receipt pending | qualified-only dispatch, independent durable authority, exact context/outcome replay and complete release provenance; final normal and instrumented suites pass 33/33; complete coverage is 12,112/13,398 (90.40%); strict builds, journal proof, original documentation/source-audit baseline, release checklist, 5/5 native adapter groups and actual native CLI/authority bridge pass; see qualified-coordinator-integration-qualification.md |
| TASK-12A-15 | qualified owner contracts integrated; native receipt pending | MR 7426951bb415483a68e9d097dd1ae78a69832ec1 and QM 0b6b6c0e4d35a218437700f8932a9f15bed44caa implement separately authorized native restoration and immutable replay; complete owner validation and actual SDK/CLI/authority recovery interoperability pass; see qualified-recovery-qualification.md |
| TASK-12A-16 | in progress | native failure escalation regression and numerical diagnosis are recorded in safety-integration-progress.md; real-model cross-owner safety and complete owner qualification remain required |
| TASK-12B-01 through TASK-12G-12 | planned / prerequisite-gated | 75 downstream tasks remain defined in task-catalog.json after A16; no production completion claimed |

Baseline completion retains the failed model invocations and the failed nested check. The successful model work is
INV-000005, generation 6; the independent recheck completes the retained artifact in generation 7 on VER-000016.
Its native runtime record retains the actual audit-document change and the completion receipt, with no `set_aside`
or `completed_by` waiver marker. Nested Alire execution originally changed PATH and made the otherwise current
MR VER-000011 appear stale. Restoring only Alire's leading compiler/build-tool prefixes makes the nested native
receipt pass; an unrelated path prefix still produces a stale-environment refusal. All five adapter acceptance
groups pass, including refusal of an unprepared baseline completion. The frozen implementation baseline remains
the five original pins; subsequent producer integration does not rewrite that historical qualification.

Earlier qualification on 10 December retained the passing 90.03% coverage audit for MR `c88e092e`.
Native producer `VER-000003` passed the aggregate but was inapplicable. The later `VER-000004` failed one of 1,222
tests because the adapter's shortened PATH hid npm; it also skipped the optional shader comparison. The adapter now
preserves SDK directories. The actual failed template case passes in native `VER-000006`, whose evidence remains
current after reopening the store. A full producer reference is still unavailable: `VER-000004` also records a
repository fingerprint different from the fingerprint of its own retained file list, despite no remaining file-list
differences. This failed record remains retained.

The original refreshed GNATdoc run reports 123 authored and 11 generated owner warnings, plus seven known frontend
limitations. MR `76d4423fc4f57ab8da77634b296360746bb587b6` documents the owning declarations; its warnings-enabled
audit exits zero with zero authored warnings and 11 generated warnings. The four missing rendered specifications
are private generic units; the frontend limitations remain retained.

MR `6b08b94a` repairs the verification writer to derive its source bindings from one immutable snapshot.
A deterministic concurrent-edit regression fails before the repair and passes after it; all 182 framework cases
pass. The final strict build passes, and native toolchain probe `VER-000007` remains current after store reopening:
the retained repository fingerprint, fingerprint of its retained file list and current file-list fingerprint agree.

The final-source instrumented suite passes 1,223/1,223 with no failures or unexpected errors. Short conformance,
the seed-1200 2,000-container/8,000-text campaign, all 79,875 fixture tensors, real Mamba2 parity and real RWKV
CPU/device generation and saved-session recovery pass. A first complete-inventory audit covers 151,403/168,594
lines (89.80%). The final accepted union covers 151,737/168,594 lines (90.00%), all 595 selected Linux sources,
258 required production objects and 390 compiled validation objects. Its 148 base processes and 13 explicitly
validated supplements exclude exploratory and failed assertions; a separately instrumented consumer emits no
additional selected production records. All 666 production source files still match the frozen source manifest.
The complete accepted receipt is retained in
`model_runner/artifacts/inkling2/obj/phase12-76d4423f-20261210/current-coverage/`; summary SHA-256 is
`2a9c052dcebe8dd63a8c5f124e75fb8b8eb7306a1dcd4216400c9fb8b51aa0fe`.
The earlier mixed-counter report is preserved separately as provisional.

A fresh final-source default-Qwen4 headless task completes in 187 seconds through native independent verification.
The separate seven-boundary grader passes, protected files are unchanged, and replay preserves generation 1 and
the exact recorded outcome. Evidence is retained in
`model_runner/artifacts/inkling2/obj/phase12-76d4423f-20261210/qwen4-headless/observations.json`,
SHA-256 `170dd84003ff755bbe4f55ad249dea78fcd372e4c28f1fa3cfa7087bbe60db03`.

The first final-source repository preflight fails 2/35,127 checks: the repairs need a changelog entry and a new
source-bound no-adapter performance measurement. MR `23fbea991952ed0a45354fb6d8c7e4a7b4e8e172` records both repairs.
All 28 frozen CPU samples pass, with paired prompt/decode medians 0.224085/0.406783 and 0.225110/0.407921 against
the unchanged 1.05 limits. Both batches retain the original throughput floor. All digests, fixed-work bindings,
source hashes, binaries, input files, archived libraries and directly linked Ada objects reverify unchanged.
The new receipt is `model_runner/docs/phase12-final-no-adapter-evidence.json`, SHA-256
`8afac8dc7463498696f9012c3a4930a03bb756301acacb3f92d71615b8b8138e`; its complete raw campaign is retained under
`model_runner/artifacts/inkling2/obj/phase12-final-cpu-20261210/`. Historical receipts remain intact.
The committed revision then passes 35,128 repository checks with zero failures. Native `VER-000008` passes the
complete aggregate on that clean revision: 1,223/1,223 AUnit cases, 35,127 native repository checks, all 227,688
conformance sequences with zero outside tolerance or refused, 79,875 fixture tensors, both long fuzz campaigns and
the checker self-test. The separate shader reproduction also passes with the host's glslang 16 installation.
The native record is nevertheless stale: its 3,721 retained file entries and current entries are identical after
sorting, while incremental cache refresh places `tiny-model.gguf` after the other binary fixtures. Full output and
the bounded ordering diagnosis are retained in `model_runner/artifacts/inkling2/obj/phase12-23fbea99-native-20261210/`.
The whole-result SHA-256 is `8cd41952c6a61cb6a52bb4298beefb4735b46368cdfd7682ef3d6ed35f72fe0e`.
No current release reference or baseline completion is claimed until the ordering defect is repaired and verified.

A clean QM checkout at `8a2cad60f8cfe7661b610d77c701934e83fcf273` freshly passes strict owner compilation, all
27 AUnit cases, the existing release structure checker, Journal GNATprove and GNATdoc generation. The documentation
frontend's existing package-renaming diagnostic is retained. The complete compiler-note audit covers 9,079/10,078
lines (90.09%), all 102 selected production sources, 37 required production objects and 43 compiled objects.
Source fingerprint is `dc086b6ce08ecf06`; the summary SHA-256 is
`27ebf1afe3d98024484213277e0809fb34a939792d8d90a9801a7bfd18ce6bc9`. All passing counters, reports, source archive,
commands and the excluded wrong-directory experiment remain under `obj/phase12-baseline-8a2cad60-20261210/`.
Its observations SHA-256 is `c5acebf4991d210198058eddab29ee23cdea52d0cf40112b46baa10a77f02cb4`.

QM `845f5e4` adds bounded strict baseline-input parsing and checks all five exact clean producer bindings before
and after resolving the current native runner reference. All five native acceptance cases and the existing 27-case
coordinator suite pass. These checks do not certify the other producers or waive programme completion gates.

MR `53bc1c678a75b8194ad5ba62d9d8f2c12f0b8363` repairs binary-fixture ordering after incremental refresh.
The independent-discovery regression fails before the repair and passes after it; all 182 framework cases pass.
The final O3 regressions also pass. An old standalone-subunit compiler error was preserved and removed from the
generated logs after the owning parent compiled successfully; native `VER-000010` retains that failed run.
The corrected preflight passes 35,128 checks. The complete aggregate then passes in `VER-000011`, which resolves
independently after reopening the store and remains current. Its whole-result SHA-256 is
`c63fc1fba40276126506514cbf91fe07e7cbb7b685ec91f02647279c05fea29a`.

The exact-source coverage audit for that repair covers 151,770/168,597 production lines (90.02%), all 595 selected
Linux sources, 258 required production objects and 390 compiled objects. All 666 instrumented production files
match the committed owner. The prior counters for all eleven rebuilt notes were discarded; only byte-identical
note records carry forward. The fresh 1,223-case passing suite, context preparation and four loaded-profile
boundary assertions supply 120 explicitly retained successful processes. The initial 151,722/168,597 audit remains
retained as below threshold. Accepted summary SHA-256 is
`f60b2a531d090df36e885a952775a720c546e48f9ee21bb28cac8617a28fb4a7`.
The complete receipt is under `model_runner/artifacts/inkling2/obj/phase12-binary-order-20261210/current-coverage/`.

A fresh default-Qwen4 task on the repaired binary completes as `PROJECT-3494DDF486468E7A`, `TASK-001`, `INV-000001`,
generation 1, operation `phase12-real-headless-binary-order-qwen4`. Native checks and the separate seven-boundary
grader pass. Protected files and `Calc.Times` are unchanged; identical replay returns the exact retained result.
Observations SHA-256 is `379ef503589367bdc15d1ecda091d43cc4db70098b08422d37881fd9213d6a01` under
`model_runner/artifacts/inkling2/obj/phase12-binary-order-20261210/qwen4-headless/`.

The clean AQS `acccaf10` baseline freshly covers 3,347/3,464 production lines (96.62%), source fingerprint
`43aec76fb66cfe55`, after resolving its root Alire context. Its unchanged full checker passes strict validation,
75/75 tests, proof, documentation and staged release validation. Summary SHA-256 is
`c2a487ccc22362ac0adca2492a062e8d87399bccb5ba0c88537004645649e762`; owner observations SHA-256 is
`e0ca6b59b006efaaa11e1121af582fc43be3b2ceea2290c9751054ed85186312`. Generated evidence remains in
`ada_quality_summary/obj/phase12-baseline-acccaf10-20261210/`; the generated tracked summary was restored afterward.
Improve's mandatory 135-case suite also passes with genuine privately installed Fish 3.7.0 and Zsh 5.9. Its complete
Phase 9 gate is running against the repaired runner. No baseline programme completion is inferred from these results.

The coordinator adapter now validates source/toolchain-bound coverage envelopes, rejecting unsupported formats,
duplicates, caller verdicts, incomplete per-file counts, impossible arithmetic and evidence below 90 percent.
All five native adapter acceptance groups pass. These format checks remain separate from producer qualification.

The third real headless coding attempt produced an edit that passes the independent boundary grader, but its native
operation timed out after 240 seconds and remains blocked. The edit appeared after 42 seconds; retained output does
not explain the remaining time. This test budget is an invocation limit, not a Phase 12 acceptance requirement.
The passing interactive coding trial and the incomplete headless operation remain separate results.

The operator's configured default is `Qwen4-35B-A3B-GSQ-RCO-IQ3_XXS-00001-of-00002.gguf`, not the 4B model selected
for those earlier attempts. The first run with this default ends after 180 seconds, with a correct independently
graded edit, but the report's `</think>status: done` is not recognized. MR
`ccc358044282e8c23a2d79e50eee65d310d692b3` makes the model adapter request the existing `--hide-reasoning` output filter;
thinking and sampling retain their normal defaults. The regression reproduces the failure before this change;
the validation build and all 30 native workflow command cases then pass.

A fresh broken-source Qwen4 run completes through native gates in 154 seconds: `PROJECT-6744D7FC9B85D14D`,
`TASK-001`, `INV-000001`, `VER-000001`, generation 1, operation `phase12-real-headless-qwen4-filtered`.
The independent boundary grader passes; protected sources and `Calc.Times` are unchanged. Identical replay returns
the retained outcome byte for byte and leaves generation 1 complete. Evidence, exact executable and both model-shard
hashes are retained in `model_runner/artifacts/inkling2/obj/phase12-ccc35804-20261210/qwen4-headless/observations.json`
(SHA-256 `47dfcefc63cf01d9b8719ebfdc2f99dff4a7c3e8efdfe32903ab9aeec86c4aaf`). This is focused repair evidence:
the earlier 90.03% coverage audit remains bound to `c88e092e`, and full qualification of the changed source is pending.

## Structured blockers and decisions

| ID | Affected work | Evidence / reason | Required resolution | Authority |
| --- | --- | --- | --- | --- |
| P12-B001 | AQ baseline environment, resolved | initial root build/test cannot resolve seven GPR dependencies; existing CI sibling setup reproduced with tracked manifests restored; configured build and 60/60 tests pass | retain the CI setup and exact dependency identities in verification receipts | environment/dependency owner |
| P12-B002 | production threshold freeze / 12E, resolved | operator approved 5 projects / 30 remediations / 7 scheduled days / 95% availability on 5 December 2026 | retain the frozen values separately from evidence collection and activation authority | operator |
| P12-B003 | Phase 12A-dependent consumers | proposed producer contracts are not implemented/committed | complete producers in dependency order and verify compatibility receipts | owning repositories |
| P12-B004 | 12E and 12G activation | actual production evidence and explicit activation authorization absent | genuine independently verified operation and later activation decision | operator / independent verifier |
| P12-B005 | strict validation interpretation, resolved | all 26 Summary production compilation units were freshly compiled with explicit -gnatwe, -gnatwa, -gnatVa and assertions; no diagnostics; the strict application links successfully; existing database dependency warnings remain recorded separately | retain actual compiler invocations and source-owner boundaries | source owners |
| P12-B006 | Summary baseline, resolved | fixtures migrated to committed Registry/Assessments APIs in acccaf10fc7d15d7db9af4abf4dad64dab7bbbbd; 75/75 tests, strict changed-unit compilation, 96.62% coverage, proof/docs/full release gate pass | retain baseline failure and compatibility delta | AQS / AQ contract owners |
| P12-B007 | Improve test-action environment, resolved | b4bbf233723e469815274c79806bfbe9a35400ee runs the original builder/flags through alr exec; tools build and Phase 9 starts | retain separate environment/acceptance results | Improve packaging owner |
| P12-B008 | Improve strict shell-completion gate, resolved | private Zsh 5.9 was compiled with its own zpty module and genuine Fish 3.7.0 was extracted without system installation; the strict test exposed and repaired post-command Zsh option completion and a stale-prompt race; 135/135 and the unchanged complete Phase 9 gate pass in 7305e50e9a05af62947e6d4487f7ee8b569fd6ee | retain the mandatory real-shell test and generated asset equality check | Improve owner |
| P12-B009 | MR aggregate release gate, passed on 9 December | the complete current-source aggregate exits zero: 1,219/1,219 AUnit cases, 35,103/35,103 repository checks, all 227,688 conformance sequences, fixture checks, both long fuzz campaigns and the checker self-test pass | retain the complete source-bound log and original failures; current coverage and other qualification obligations remain separate | MR owner |
| P12-B010 | MR production line coverage, met for c88e092e on 10 December | the audited union covers 151,780/168,594 emitted production lines (90.03%), all 595 Linux production sources and 390 compiled objects; all 666 producer source hashes match; the corrected 33-process conformance merge reproduces byte for byte and rejects flattened inputs | preserve the audited report, raw conformance inputs, counters and hashes in model_runner/artifacts/inkling2/obj/phase12-c88e092e-20261210/current-coverage/; summary SHA-256 7606465242a72c1943c78f5642f0d3f17a6d880bb20078f8938bad89be37e750 | MR / measurement owner |
| P12-B011 | Improve public API documentation audit, resolved and committed | six CLI helper specifications are documented in 7305e50e9a05af62947e6d4487f7ee8b569fd6ee; the unchanged complete Improve GNATdoc audit exits zero with no diagnostics | retain the source-bound warning-free audit | Improve owner |
| P12-B012 | MR authored public API documentation, resolved | forced owner validation passes with no owner warnings; the public audit reports only 11 generated Alire configuration warnings; all 222 public library specifications have generated pages; seven frontend errors are confined to private protected/task declarations and retained in full | retain the source-bound public audit, strict build and documented frontend limitations | MR documentation owner |
| P12-B013 | MR suite-stage timing, met on 9 December | the 1,219-case current-source suite costs 238.19 CPU-seconds against the unchanged 300-second bound; one assertion fails on a stale generated warning log, and the repository stage separately fails | retain the timing result separately from the failed acceptance result; complete the unchanged aggregate after repairing its evidence failures | MR validation owner |
| P12-B014 | MR strict long-fuzz failure, regressions pass | native VER-000002 fails seed 1 case 275; residual rejection and IEEE classification repairs pass 1,099/1,099 strict AUnit cases and the unchanged 2,000-container/8,000-text campaign with zero internal faults; a later current-source seed-1200 campaign exposed and repaired two further NaN validity exceptions, then passed all 2,000 cases with zero internal, escaped, invalid or slow outcomes | retain both failed traces and the focused current-source receipt; pass the unchanged full gate and commit before advertising a producer revision | MR inference / validation owner |
| P12-B015 | MR performance evidence, met for the recorded binding | the 586-source binding `8153ab...`, both probe binaries and the same 19 dependency archives passed the frozen 28-sample matched CPU protocol; batch prompt/decode median ratios are 0.168895/0.455512 and 0.218390/0.430065 against unchanged 1.05 limits | retain this historical receipt; current-source requalification is tracked separately in P12-B022 | MR measurement owner |
| P12-B016 | MR manual completion evidence, repaired | the exact passing receipt atomically retained by a completed manual handover remains applicable across that single generation; unlinked records, reopened work and changed sources remain fenced; 168 framework, 17 workflow and the complete 1,139-case native suite pass with the strict owner build | retain the failed regression, exact source/binary bindings and unchanged history; qualify the repaired source in the remaining aggregate gates | MR verification owner |
| P12-B017 | MR strict device nonfinite refusal, repaired | real local Vulkan tests exposed premature scalar validity exceptions in route-share and vector guards; raw-array classification restores controlled refusal and unchanged outputs; 4 Vulkan oracle cases, all 67 native Inkling cases and the owner strict build pass | retain failed traces and expanded NaN/infinity regressions; complete current-source suite, coverage and aggregate release qualification | MR device / validation owner |
| P12-B018 | MR Vulkan-enabled complete-suite stall, harness leak repaired | the stalled run retained three fake MCP helper trees because the command/hooks test cleaned them only on its normal path; it now unconditionally stops MCP servers, restores settings, closes an open config and removes fixtures on exceptional exit; the exact case passes and leaves no helper process | retain the terminated run and targeted repair evidence; confirm once in the final aggregate gate rather than rerunning the suite separately | MR process / validation owner |
| P12-B019 | MR named context profile and task inspection, repaired | the handler reads typed settings and rejects unsupported or empty values; it also reads completed analysis results from native task state and top-level readiness reasons from the effective view; focused context/inspection, CLI 143/143 and workflow 27/27 pass | retain the focused receipts and include the one changed body in the final source-bound coverage/performance reconciliation | MR context / CLI owner |
| P12-B020 | MR current-source baseline requalification | 9 December inspection finds 14 changed production files since the coverage-completion revision; the first current aggregate fails strict compilation on Qwen4 layout; the whitespace-only repair passes the 120-column syntax/style check | complete the unchanged aggregate and current-source coverage/proof/documentation reconciliation; retain all failed attempts and commit the verified owner repair before advertising a producer revision | MR validation / measurement owner |
| P12-B021 | MR compilation evidence refresh, resolved | forced strict runner/test builds and checker compilation/relinking clear the stale evidence; the exact warning case passes and the final repository audit passes 35,103/35,103 | retain the original failed suite/audits, genuine recompilation logs and final passing audit; no warning log was hidden or removed | MR build / validation owner |
| P12-B022 | MR current no-adapter performance binding, resolved for the recorded source | both frozen seven-pair batches pass: prompt/decode medians 0.220838/0.413840 and 0.225159/0.416265 against unchanged 1.05 limits; both batches retain the fixed throughput floor; all 28 digests match | retain the source-bound receipt and persistent raw artifacts; invalidate applicability if any bound source, binary, input, dependency or protocol changes | MR measurement owner |
| P12-B023 | AQ transitive coverage inventory, resolved | 047d2218d0954105d57649af97c1935754e8653b retains all 595 selected Linux source files with no phantom ancestor objects; 60/60 tests, strict validation, 12,183/13,409 production lines (90.85%) and the clean release check pass | retain the qualified clean-tree binding and preserve the unrelated owner experiment | AQ measurement owner |

## Observed baseline commands

All results below are actual local executions on 3 December. These are separate from historical coverage reports.

| Component | Forced validation build | Existing test action | Additional checks |
| --- | --- | --- | --- |
| QM | passed; explicit QUALITY_MANAGER_WARNINGS_AS_ERRORS=true rerun passed | 27/27 passed | fresh matching coverage 9,079/10,078 (90.09%); Journal proof and static release checker pass; GNATdoc exits zero with a package-renaming diagnostic |
| AQ | initial dependency failure; passed after documented CI setup | initial dependency failure; configured 60/60 passed | fresh exact coverage 12,125/13,369 (90.69%); GNATdoc exited zero with package-renaming diagnostics; release checker passes |
| IMP | passed | strict validation builds pass | strict 135/135 with genuine Fish/Zsh; optional runtime schema, end-to-end, SIGINT, CLI and external-model checks pass | exact 8,794/9,630 (91.31%) coverage; SPARK proof, warning-free GNATdoc and full Phase 9 gate pass in 7305e50e9a05af62947e6d4487f7ee8b569fd6ee |
| MR | passed | 1,099/1,099 passed | full aggregate exits 1: repository stage 53 failures; numerical conformance 227,688 sequences, zero outside tolerance; fixture cleanliness passes (quiet/faint tensors are diagnostics) |
| AQS | passed with dependency warnings | initial compile failure; repaired fixtures pass 75/75 | strict changed units; 3,347/3,464 (96.62%) coverage; SPARK proof, GNATdoc, staged release and full checker pass |

The original failed commands and configured reruns remain distinct evidence. AQ's existing CI intentionally resolves
sibling development links into generated Alire state while restoring tracked manifests; no producer source was changed.
That configured run used local database revision 4583c554293743ce0b5b61c5d5fe4da4629ca70f and project_tools revision
d6779d2509ac6859ee15363328e868e5b62fb992; these differ from the older CI checkouts and must not be conflated with them.

The registration acceptance suite caught an incorrect native custom-field lookup before task completion. Its repair
rejected accidental candidate duplicates through public transitions, retaining history and the original TASK-001–094
bindings. No remediation/assessment/model execution was launched. A later fixture assertion was corrected to compare
exact bytes before/after rather than assuming Text_IO newline behaviour. Successful final acceptance evidence is
retained in the final native receipts below.

Native receipts now record the baseline catalogue on VER-000002 and registration on VER-000003. Both passed their
actual catalogue and three-case AUnit profile and completed through native gates. TASK-003 is running for the baseline
audit. These receipts certify programme registration, not the 91 later tasks or the overall Phase 12.0 gate.

Fresh coordinator coverage discarded an invocation from the wrong working directory and a mixed-environment
compiler-note run. The accepted measurement rebuilt application and tests in the same tests-crate Alire environment,
reset all prior counters, passed 27/27 cases and CLI checks without profiling errors, and reconciled matching gcov
records by production source path and line. All 10,078 eligible lines remain included. Historical committed coverage
reports were preserved; generated measurements stay outside Git.

The full MR aggregate was allowed to finish: 227,688 conformance sequences produced zero values outside tolerance,
while the repository quality checks failed. Fixture cleanliness passed; quiet and faint tensors are diagnostics.
The checker exited 1. This is a failed full gate, despite its
passing numerical comparisons and AUnit suite.

Model Runner's baseline repair has a separate native receipt, `VER-000001` and immutable result
`RES-E158E5FC3185EBF5`. Its repaired working tree passes 34,555 repository checks and all 1,099 AUnit cases.
The full conformance sweep again passes 227,688 sequences, now explicitly recording 32 architectures,
28 formats and six shapes, with zero disagreements or refusals. Fixture sensitivity checks 79,875 tensors
with zero unread, unwanted or refused fixtures. A separate long campaign passes 2,000 container cases and
8,000 text cases with zero escaped, internal or undocumented outcomes. The native aggregate still fails its
140-second suite CPU bound and records generated Alire configuration changes during the build. Its complete
output was exported through the public Results API. These working-tree results do not advertise a new
committed integration contract.

The stronger checker completed on 4 December as `VER-000002`, with `passed=FALSE`; native `TASK-058`
remains running. Both runner and tests used validation, including the runner dependency. All 1,099 AUnit
cases, 34,555 repository checks, 227,688 conformance sequences and 79,875 fixture tensors passed again.
Suite and repository costs were 273.15 and 220.75 CPU-seconds; the checker's load rule deferred their
timing verdicts, so this run does not resolve P12-B013. The long container campaign found one internal
fault at seed 1 case 275, despite zero escaped exceptions and zero invalid accepted containers.
The separate text campaign passed 8,000 cases. The full exported log has SHA-256
`e0dd62d5459368c70da164a84b8f85ea1b18e7978a752079089ea3eb44f0e543`.
The standalone strict reproducer returned `INTERNAL_FAULT`. Debugger inspection found a NaN in the
first layer's residual, followed by validity exceptions in normalization and the next SIMD product.

The targeted owner repair rejects a non-finite host residual with `Tensor_Non_Finite_Value` before the
next layer or final projection, fails the session and leaves the context position uncommitted. It also
allows `Kernels.All_Finite` to inspect IEEE encodings in scalar tails without a preceding validity
exception. Bounds, range and overflow checks remain enabled. The strict GGUF suite passes 88/88,
including seed 1 case 275, finite rows and infinity/quiet-NaN/signalling-NaN inputs at every position
of lengths 1 through 17. The unchanged long campaign now reports zero internal/escaped/invalid/slow
outcomes, 1,211 prepared models and 1,203 successful forward passes; the formerly internal outcome is
a controlled refusal, not an additional successful inference. The 8,000-case text campaign also passes.
The earlier 79.22% measurement predates this residual repair and cannot establish coverage of its new
lines. Neither these targeted checks nor the historical coverage qualifies the current source for release.

The subsequent full AUnit run on the repaired source passes 1,099/1,099 with zero failed assertions or
unexpected errors. Its strict build uses `alr build --validation --profiles=model_runner=validation`
from the tests crate. The suite log has SHA-256
`c74de900268685e685b0a58c6c88848e1e8dd939374a21904615c5d71246d962`.
The separate `/usr/bin/time` diagnostic records 490.93 seconds wall time and 346.00 seconds of aggregate
user/system CPU time; this is not the aggregate checker's stage-timing verdict and does not resolve P12-B013.

The post-repair `./bin/tests check --repository` exits 1: 34,555 checks, one failure for the active
`no_adapter` measurement fingerprint. Its prior source-bound performance evidence is preserved, rather
than relabelled for the new source. Repository timing was deferred by the unchanged load rule; no timing
pass is claimed. P12-B015 requires a fresh matched CPU measurement before that ledger can be updated.

The final shell qualification used genuine Fish 3.7.0 extracted under `/tmp` and an upstream Zsh 5.9 compiled under a
private prefix with its zpty module at the compiled installation path; no system package was installed. The mandatory
behavior test exposed a real generated-Zsh defect after the command word and a stale-prompt race in the zpty fixture.
Both were repaired without weakening the assertion. Model Runner commit
`401ec31d617dcf1a0b057c454cdbbbc14e327c75` first completed its positive inference source closure; dependent Improve
commit `7305e50e9a05af62947e6d4487f7ee8b569fd6ee` then migrated the optional-runtime fixture to the committed Ada Quality
APIs and retained the six warning-clean CLI specifications. The uninterrupted Phase 9 command passes strict builds,
135/135 mandatory-shell tests, all five optional-runtime checks, GNATdoc, GNATprove, exact 91.31% coverage and repository
policy. Proposed production thresholds remain a separate pending decision.

## Commit and evidence discipline

Native task identifiers, actual command exits, evidence digests and committed revisions will be added as they are
observed. A task is complete only after its criteria, contracts and required verification pass and its source is
committed before dependent implementation. Native project-local dependency completion cannot waive a missing
cross-repository compatibility receipt. Pending threshold approval does not prevent independent baseline inspection.

Phase 12.0 gate: not yet passed. No later phase or production qualification/activation is complete.

On 5 December 2026 the operator approved the frozen production-qualification thresholds: at least five eligible
projects, thirty independently verified remediations, seven scheduled operating days and 95% availability. Catalogue,
adapter source, targeted acceptance source and targeted acceptance binary have SHA-256
`9a36a66e4e2b2966402b53b2ea5d3f2cd1f2f75bf170bbe551a0997f57a59a1f`,
`9ef8abaaf6ce3c93405ea0e1ac98510bc0c6e80fd5edadaf171700cc57cbda55`,
`dcd4e5aa4743051892334c96026db44dde779fd9733967d7f6a637597e73c467` and
`c161146c540f3cce7baa5812284c589579157fe1ea483d61b08416dc2b6f9a3c`. Exact catalogue validation passes and the
affected native acceptance executable passes 3/3. Catalogue replay preserves all 94 task mappings and accepts native
requirement `REQ-P12-014` with actor `operator:phase12-thresholds`; event `event-000000645.rec` has SHA-256
`08412440c6995f2aa70d748807b9ebf21a4d9c68551f276f4b8a2fe9daf8c1fd`. This resolves P12-B002 only: it supplies no
operational evidence and does not authorize activation.

## Continued baseline remediation

The operator requested completion of every baseline gate. Source repairs remain in their owners and thresholds
remain unchanged. Package installation is authorized within that work, but `sudo -n` requires the operator's local
password; the reviewed four-package command was provided for local execution. No password was requested or stored.

A full diagnostic CPU profile passes all 1,099 AUnit cases and reports no lost samples. Approximately 31% of sampled
cycles belong to idle worker waits. Shortening the ordinary idle spin and using the existing accelerated CryptoLib
SHA-256 API for streamed campaign file hashes passes 104 CPU backend cases and 11 paired campaign cases, including
independent SHA-256 padding/read-boundary comparisons. It does not resolve the timing gate: a subsequent quiet-host
suite costs 248.57 CPU-seconds against the unchanged 140-second bound. That failed diagnostic was stopped during its
repository stage and cannot be treated as a completed release run.

The next repair bounds the extended active wait requested by `Rouse`, preserving the existing job publication and
lost-wakeup protocol. All 105 CPU backend cases pass, including a new regression proving that a roused idle worker
parks without `Rest` and still wakes for an exact product. Its subsequent check passes 1,100/1,100 cases but fails
the unchanged suite timing bound again. It also retains the stale performance-ledger failure; the diagnostic was
stopped during short conformance and is not a completed release run.
No timing pass, performance qualification, new coverage measurement or committed producer contract is claimed yet.

The first Model Runner documentation batch is applied: package descriptions, 378 curated record descriptions,
normalized inference contracts and the four shared core specifications. A comparison confirms that non-comment
source lines are identical. Existing contracts are retained; missing error literal descriptions come from the
canonical diagnostic catalog. The complete owner audit reports 2,693 warnings, down from 3,603. Improve's unchanged
complete audit now exits zero with an empty diagnostic log. Neither audit excludes a public API or suppresses warnings.

Timing evidence correction: the checker originally counted field 13 and field 14 of `/proc/self/stat`, omitting
system CPU time. The parser now reads exactly fields 14 and 15 after the complete parenthesized process name,
including names containing spaces or `)`. All 12 release-gate regression cases pass under strict validation.
The 140/195-second bounds are unchanged. Earlier checker figures above remain retained observations but are
under-counted, not accurate totals of user and system CPU time. Independent `/usr/bin/time` totals remain separate.

The 67 native Inkling cases pass after the bounded-wait repair, but independently consume 180.95 user plus 47.33
system CPU-seconds. A targeted diagnostic profile still attributes substantial cost to worker publication reads.
Cache-line isolation of publication and completion counters is being tested; no benefit is claimed before measurement.

That cache-line experiment passes the 67 cases but consumes 204.80 user plus 40.15 system CPU-seconds and demonstrates
no improvement. It was removed. Its failed performance hypothesis remains in the diagnostic logs; it is not part of
the proposed source repair.

The next repair applies the existing inline-work bound to small matrix dispatches. Explicit parallel APIs remain
available and are still exercised. All 106 backend cases pass, including exact comparisons between serial, automatic
and explicit parallel products, untouched output tails, crossover batch sizes and closed-pool refusals. The most
costly DSpark regression passes unchanged in 18.72 wall-seconds and 29.15 aggregate CPU-seconds; its earlier diagnostic
wall time was 34.47 seconds. A full unchanged development gate is running to establish the remaining suite cost.

A new persisted task-command regression exposed a genuine alias defect: `/task revise 1` did not expand its task
number even though `revise` is supported as `edit`. The numeric task-argument mapping now treats both alike. The
regression passes through the actual command dispatcher and reopens the store after each mutation; it checks
dependency cycles, permission narrowing and refused widening, read-only views, lifecycle transitions, unchanged
edits and rejected requests that must preserve the definition. This is fixture evidence, not production completion.

A second comment-only documentation batch adds 274 curated Code Health descriptions. Generated shader package
descriptions are also reproduced by the Ada generator, with compiled shader words unchanged. The final strict build
passes after these consistency corrections. A new complete GNATdoc audit is still required to count remaining debt.

The subsequent unchanged short development check passes 1,103/1,103 AUnit cases and all numerical, fixture and short
fuzz comparisons. Its 34,557 repository checks retain one failure for the stale `no_adapter` measurement fingerprint.
The corrected suite and repository costs are 234.27 and 259.95 CPU-seconds; timing verdicts are deferred by the load
rule, so neither stage establishes a timing pass. The complete log has SHA-256
`fdb30d40c028eaa7ea87fea2722a798e49768beaaf8dcf0616c988a1b3f21014`.
It predates the next checker and harness-identity optimizations and is not a full native release receipt.

The exact substring-search regression passes all 13 release-gate cases, including arbitrary byte values, shifted
String bounds, empty patterns and upper index bounds at `Positive'Last`. The first full search experiment retains
the same 34,557 checks and single stale-measurement failure, at 209.17 CPU-seconds. Profiling identifies additional
unchanged naive scans in error-code auditing. Those now use the tested exact search, fold each immutable input once
and retain previously established code-name membership. No check, denominator, timing bound or warning rule is removed.

The second complete GNATdoc audit exits zero and records 2,420 owner-prefix warnings: 605 entities, 810 enumeration
literals, 665 components, 296 parameters, 35 return values and nine generic formals. Its diagnostic log has SHA-256
`4c65d806d8158853958a70c39d79d997c620ef5cd1a30f47162af10cbd66ae4d`.
The next seven Code Health adapter specifications add 107 reviewed descriptions and preserve every non-comment line.

Genuine distro interpreters and the real Zsh zpty module now work in a private read-only `/usr` overlay using the
installed namespace tool. The effective user identity is unchanged, and no host package installation or substitute
interpreter is involved. A strict Improve run on an older executable still fails completion behavior, so it is not
accepted as qualification. Concurrent edits to the completion generator, generated asset and behavioral probe are
preserved. The final strict run must bind to stable sources and their rebuilt executable.

Summary's strict-build interpretation is resolved with fresh owner compilation. Explicit warnings-as-errors applies
to all 23 production bodies and three standalone specifications, with assertions, full warnings and validity checks
retained. All 26 compiler invocations pass without diagnostics and the application links successfully. The body,
standalone-specification and link logs respectively have SHA-256
`91994d2779b0dbd1e89d596fe2211089d49b911c50fcdf9ce619ee6666ee94f4`,
`d0f5a643b360fa792361c21242f03b19abcad6b54fa6528e6e4f624796d82c07` and
`744eb3941c3ac2e897bf9b78146593943ad5ba325e59aa24136ffd262627ea00`.
The earlier database dependency warnings remain recorded; no warning is suppressed or relabelled as owner evidence.

The seven adapter specifications pass their strict compilation. A separate complete repository profile reports no
lost samples and attributes approximately 73% of sampled cycles to the public-caller audit, including repeated copies
of its gathered source. Its 34,558 checks have two failures: stale performance evidence and an inventory false positive
that mistakes the new helper's `Text` parameter for an AUnit `T` parameter. The helper now names its input `Source`;
no test is omitted or exempted. The caller audit now shares one immutable source snapshot and preserves its existing
caller filters. Its strict rebuild passes. All 14 release-gate regressions pass before that snapshot optimization;
fresh regression and repository runs remain necessary for the new build.

A private current-source workspace is prepared for the next instrumented coverage run. Its initial Alire generation
fails because automatic updates are disabled and its new lockfile has no dependency solution. An explicit local-pin
resolution succeeds, followed by strict runner/test configuration generation. Instrumented objects and the runner
remain isolated from the ordinary executable used by concurrent owner validation. No new coverage percentage is
claimed before the campaign and complete executable-line reconciliation finish.

The shared caller snapshot passes all 14 release-gate regressions. Its complete repository run retains 34,557 checks
and consumes 100.24 CPU-seconds against the unchanged 195-second bound. The two failures are stale performance evidence
and duplicate database warning logs from the first coverage build's shared dependency subdirectories. Those uniquely
named generated directories have been moved intact into the private workspace. Warning allowances remain unchanged.
The diagnostic repository log has SHA-256 `bcbf6918692774ff153171b636ab62ec17c947d51937bc7d70c57ab1efc6abde`.

Full GPR build-tree relocation now keeps coverage objects outside shared warning-audit directories. The strict
instrumented runner and harness compile successfully. Their private-source snapshot includes the existing untracked
host-reference units; the first harness build correctly fails when these are absent. The suite's first launch also
fails before running cases because relocation leaves its normal disposable `tests/obj` fixture directory absent.
After creating that directory and resetting only this campaign's counters, the complete instrumented suite is running.
These setup failures remain recorded and are not counted as successful test campaigns. The selected Linux production
source directories are confirmed by GPR inspection and retain all 586 physical Ada sources.

The third complete GNATdoc audit records 2,001 owner-prefix warnings and exits zero. It has SHA-256
`173ba97b1ce9a5773d8539a1b75be966d6cb4e5ce04a261b34964a5e134ee42b`.
Its 28 new entity warnings expose tags preceding existing descriptions; the original prose is restored before those
tags, with all non-comment source lines identical. No public unit or diagnostic is excluded.

Improve's explicit external-model compatibility run passes with the local 833,592,096-byte Qwen35 GGUF pinned to
SHA-256 `37ae482d336108d23516fa35e8e0c4126688d81018b87178a18d752a1357814f`. Constrained real-model inference returns
`Proposal_Ready` in 39.96 seconds. The CLI completes in 62.34 seconds, rejects the wrong model digest without creating
state, persists exactly one valid plan and uses the documented deterministic refinement fallback without inventing
agent provenance. This does not claim that the CLI accepted model refinement. Binary, fixture and model identities
match before and after the run. The complete log has SHA-256
`fa0c32caccc2d8cbfab7bf1ad51d5af8cff3dc561bf2c1575fd2a98747bd6e7c`.

The private instrumented runner suite finishes with 1,102 of 1,105 cases passing, three assertion failures and no
unexpected errors. The complete failed-run log has SHA-256
`c61f11c42231b49304c0b5ea7a9b459f6047e0cac8b65dc6da3db905f441f006`.
All 857 recorded source/configuration identities and both executable identities match before and after the run.
The failures concern two native confinement probes and project-sensitive command identifier normalization; they
remain under investigation. Reconciliation of 379 object-note files, including production generic instantiations
in the harness, covers 130,671 of 163,668 emitted production lines (79.84%). The selected Linux inventory retains
all 586 physical Ada sources. This failed diagnostic does not meet the 90% baseline gate.

The three failures are traced to fixture assumptions, without changing production behavior. A workspace below `/tmp`
is masked by the native boundary's private writable scratch mount: the outside marker now has an explicit read-only
input binding, retaining every original write, symlink, descendant and host-integrity assertion. Campaign and learning
groups each pass 11/11. The command reader previously inherited padded task names from an ancestor project; its new
fixture creates real configuration and tasks through supported native APIs and restores its working directory on
success or failure. Its complete tools/grammar group passes 39/39. These targeted results do not replace a fresh full
release run. The updated instrumented harness reports a changed-checksum diagnostic for its old test-unit counters;
the failed full-suite production reconciliation is preserved separately and is not relabelled as a successful run.

The fourth complete GNATdoc audit exits zero with 1,707 owner-prefix warnings and seven frontend internal errors on
protected declarations. Its complete log has SHA-256
`ea3dd3d095bf3732c621dd227024fcdaabfb7366c2fb930a00564a0946e04ddc`.
Another comment-only batch adds 200 curated descriptions across inference policy, language adapters, progress,
trajectory capture and interleaved quantization layouts; all non-comment source lines are identical.

Two additional command regressions pass against reopened native state. Requirements, specifications and decisions
retain revisions, links and lifecycle through their actual CLI commands, including renumbering and refusal of retired
edits. Task-tree commands deduplicate split titles, retain separate child approvals and leave rejected/cancelled work
in its original component during rehoming. A new document-format group covers Markdown front matter, RST directives
and list tables, and horizontal/vertical AsciiDoc tables. It exposes a real importer defect: AsciiDoc headers were
skipped and an unclosed final cell was dropped. The owner now shares bounded cell parsing, retains header roles and
resets them between tables. All three format cases pass, including reordered columns and optional closing bars.
The full current framework group passes 160/160. Its log has SHA-256
`7e1441dec7b1196933519e91067b40d44d9cf976792a87aab74eb1572bafde6f`;
the format-boundary log has SHA-256 `794f65b137090ebad377d46d8f75d6de17d99175f55db12eaa979b312383aa62`.
The changed importer requires fresh current-source coverage; earlier counters are not treated as coverage of it.

The fifth and sixth complete GNATdoc audits exit zero with 1,386 and 1,139 owner-prefix warnings respectively. Their
logs have SHA-256 `5936d1be7043d03e028f459907d6b3d02404dd1a2a4d90bc36cd5d59fcb1ed04` and
`0504efe59866b1fa31db2c762a965425e4533ccad2dd35de625078e0aff01c4a`.
The same seven unsupported protected-declaration frontend errors remain visible. Another 96 CLI/transcription
descriptions are applied; further documentation is being completed in a private full-source copy before one final
comment-only patch. No owner or public source is excluded from that copy's audit.

An immutable ordinary harness snapshot reproduces the three already repaired fixture assumptions; it is retained as
a failed timing diagnostic, not release evidence. A separate native Inkling profile passes all 67 cases and identifies
ordered scalar attention scoring and quantized projections as the main CPU costs. Its sample stream loses 28 samples,
so percentages are diagnostic only. An isolated scoring experiment retains scalar multiply/add order and validity
checks; it has not been applied to the owning repository or qualified for performance. The complete independent
numerical conformance sweep is running with the instrumented current-source harness to extend meaningful coverage.

The completed private public-API audit exits zero with no authored-source documentation warnings. Its 11 remaining
owner-prefix warnings concern generated Alire configuration. Every one of the 222 public library specifications has
a nonempty generated page; 34 private library units are classified separately by the configured public mode. The
seven frontend errors all name protected/task declarations after their units' private boundaries. Those errors and
all dependency diagnostics remain in the full log, SHA-256
`d5082d2fc2ba93b485fde762c7551edfce01fb5af054b40107b09bfcb777b72c`; the page/error inventory has SHA-256
`c053270630e5c8eb35d9b6bad5b98447e3d8c6cbb27e46e743a7507747acf1e6`.
All 257 audited specification/main inputs match the owner byte for byte; their binding inventory has SHA-256
`ae3bef97a13b5ac20622209a038dff3e8e2757bd25fa5038d161e6fb6f915274`.
The final batch is applied to 133 authored source files. Declaration and body tokens are unchanged; nine private
instantiations place their documentation after the private keyword to accommodate the extractor. The unchanged
`alr build --validation -- -f -j2` command passes with no owner warnings; its log has SHA-256
`605d46d20432906f631c071bec59ba32e7b7835f65abec12c460322d27edeb68`. Existing database dependency warnings remain
recorded separately. This is a documented public audit, not a warning-free audit of generated or private
implementation declarations.

The first isolated scalar-scoring experiment passes all 67 native Inkling cases, with zero failed assertions or
unexpected errors. The complete log has SHA-256
`2dbaa57ce6b4c86c2855dfca0ff0824e0a33ba6e1cf229ddb1a48a754465d167`.
Its overlapping CPU/wall timings do not qualify a performance gain or the release bound. A further private refinement
uses constrained head-array parameters to retain scalar reduction order while moving array-shape checks to the call
boundary; it has not been applied to the owner or qualified. The failed full-suite coverage summary and raw records
are preserved separately before any later cumulative reconciliation.

Three final tuning descriptions clarify counts, attention target workgroups and positions per slice without changing
declaration tokens or line counts. The repeated complete audit retains zero authored-source warnings, 11 generated
configuration warnings and the same seven private-declaration frontend errors. Its final log has SHA-256
`2e9abf24e6f9575293feb6e1adc9b0343c02d8f1085498873ba6bed3410f6620`; the unchanged page/error inventory remains
`c053270630e5c8eb35d9b6bad5b98447e3d8c6cbb27e46e743a7507747acf1e6`. The final 257-input owner binding has SHA-256
`3ec2934a5e3bc6d4061bfb82bef605fb7fe670cedb98f6dbc4acd70ce903c7d3`; the earlier binding is retained separately.
The subsequent strict owner build passes with log SHA-256
`7d667b232cb7448be0c984e1b6db5fc3a8eb718509f789b722615d1d648a6a3b`.

Three further actual-command regressions cover work selection and refusal without implicit approval or retry,
atomic confirmed configuration changes and executable admission, and decision/instruction standing. Reopened native
state proves that accepted decisions govern settings, unaccepted decisions do not apply, instructions cannot grant
permissions or configure settings, and withdrawal remains idempotent. All 163 framework cases pass in the isolated
native harness; its full log has SHA-256 `15e3df124fdd378ea16414dfd5ca7d27728ea572b477e5e20600b2c53c896de4`.
These tests are applied to the owner; full current-owner qualification remains pending.

The constrained-array scoring experiment passes all 67 native Inkling cases and the complete independent native
numerical sweep: 227,688 sequences, 6,056,520 checked logits, zero values outside tolerance, refusals or unlearned
cases. Its 11,423 declared non-applicable cases remain visible across the unchanged 32 architectures, 28 formats
and six shapes. The full sweep log has SHA-256
`85827ad6df7f42bd989e7ed640e0d0bcf64fc0f31fb34f36c13ab2b362cf99d6`.
This establishes numerical conformance of the private experiment. Concurrent load prevents performance qualification;
the experiment is not applied to the owner. The separate instrumented sweep remains in progress.

The final strict owner harness build passes in 339.47 seconds; its log has SHA-256
`bc9d8b1c12d4e9ff6ec4fd484fc17896f16ba7c13e5e5444200ffc4e77bb9d05`. Its subsequent complete suite runs 1,113
cases with 1,111 passing and two assertion failures in CLI initialization and reranking. Another suite is observed
using the same checkout and fixed fixture paths. The failed result is retained with log SHA-256
`d56e1e278fdcbafd9cc63566a78eff4c0fb0e3cc9a63a91afa287fc979fb0d9c`; it is not qualified. Both failed cases pass
with byte-identical current binaries in a private source copy, and a complete isolated rerun is underway. All 586
selected production sources match the owner; that binding has SHA-256
`b7336cf0ea1c1ae184a8dbddab909dff27db88068a6eeca4b8b9b5d04765f3a8`.

A bounded real-model native headless-work proof passes on an explicitly requested passage edit. The local Qwen3
8B Q4_K_M model is 5,027,783,488 bytes with SHA-256
`d98cdcbd03e17ce47681435b5150e34c1417f50b5c0019dd560e4882c5745785`. The actual adapter executes one model-issued
edit of `src/calculator.adb`, changing subtraction to addition. Its native independent `VER-000001` passes and the
fixture task reaches `complete`. A separately invoked strict Alire oracle fails on the original broken source and
passes after the model edit: 1,089 addition pairs, both integer boundary identities and both overflow refusals.
The model may write only that body; the interface, oracle, GPR, Alire manifest/lock, settings, binary and model retain
their before/after hashes. The protected binding has SHA-256
`32989cd9c08abbf0ef40dae7ff2b5fbc71f300a178492ea84ce9863adb954e50`.

Exact canonical replay returns the same successful bytes with one invocation retained. Changing the timeout under
the same operation identity is refused with `MR-FRAMEWORK-0012` and creates no second invocation. The successful
outcome has SHA-256 `d64722c411653d68c37f31ba6e70803a55ada273e6b80a2f83a9f949004c6697`; the native fixture receipt
has SHA-256 `185924c324915e2ee7d55cda0b39de09d04a84d7d5d231561bde312670f0cacb`. Three earlier real-model failures
remain retained: two small-model search loops and one larger-model invalid-reference/unexecuted-text response.
All three preserve the protected inputs. This is a bounded passage-edit proof, not a general coding-quality claim
or the runner's aggregate release receipt. Two unrelated Alire temporary-toolchain warnings remain visible.
The proof report has SHA-256 `2d0d424ba210b741bfa7c8b562a7c47b70e6820dacf2d96c058273d2ae18139d`; the retained
archive, including the public-API Ada fixture setup source, has SHA-256
`cb1a32529894a3cd09768174638b22be80b89aaddc97b65b0d522ef8a0707d52`.

The older instrumented conformance sweep finishes successfully: 227,688 sequences, 6,056,520 compared logits and
zero outside tolerance, refused or unlearned cases. Its full log has SHA-256
`aae337fe3ab67dc5bee04bf76bb8e5f5ea6178c6d98089aa854dbf62a38a2e88`. Cumulative reconciliation retains all 586
eligible physical sources and 380 object notes, including harness instantiations: 131,608/163,675 lines (80.41%).
The summary and raw records have SHA-256 `823bb70a95e8d197fa046a1dd3d8b70475efd847baf588c34b00678a9562bf22` and
`178cfbb24c98e68885033a5a5ee142af66c6783a07276bcfd3651cf6f4a52fba`. This remains below the unchanged 90% gate
and does not substitute for the final-source campaign now being built separately.

The first isolated complete suite passes 1,112/1,113 with no assertion failures and one setup error: the stack-frame
check cannot search the omitted root `obj` metadata. Its failed log has SHA-256
`5e75b8c5375ce244332645a5fbe7f041b17abef25943fbcd53fdbff26693a0d4`. The actual compiler frame, ALI and diagnostic
records are copied from the owning build and archived; the unchanged stack-frame check passes. A second complete
isolated run retains that metadata. Its result remains pending. The 586-source binding still matches exactly.

The second complete isolated native run passes all 1,113 cases with zero failed assertions or unexpected errors.
Its complete log has SHA-256 `93c9dcbeabd505497e8a611a2e653e5a89f99e8ea7434e8d1b17c0bc094f7357`. All 586 production
source identities still match the owner and the before-run binding. Runner and harness binary SHA-256 values remain
`3769595f488a3045f6c1325aeb8c5e12c795293613ffa08feb3b82034439fe75` and
`2ac4f8cbf7542056f1af78b121cf2c52262ccac92bf6abfb4be0e9f46db6f949`; both binaries and compiler metadata are
archived. This resolves the isolated functional-suite result, without claiming a quiet timing or aggregate release
pass. The separately relocated final-source instrumented runner builds successfully; its build log has SHA-256
`1f70d46871b07f9d129a1d747db5eaf17c680c5f9740827e64ed2a92c551273f`.

Two further command regressions pass all 165 framework cases on the host. Inspection queries preserve source,
configuration, requirement standing and task approval while following the actual repository graph. Evidence views
retain invocation, agent, context and verification identities, including normalized identifiers and explicit opt-in
for large payloads. The full framework log has SHA-256
`1bc2ef3b501d16b15079f4a90bd8dba81bbbe75104d5457b38e296119b25f7c0`; the owner strict harness build passes with
SHA-256 `b32f903da64d4ae24e673287bc7cc6e799b2ac833dd09f68b916f1bf5e6b01a7`. The earlier sandboxed group run's
bubblewrap namespace failure is retained separately; the host rerun uses the unchanged confinement assertions.

Five independently registered workflow cases also pass: manual workspace integration, preservation and explicit
resolution of conflicting edits, evidence-preserving issue dismissal/restoration, read-only completion, and repair
after failed verification. The failed check remains false after the separate passing retry; an ineligible verify
command creates no evidence. Completion preserves candidate approval, permissions and source across quoted and
tab-separated paths. Their log has SHA-256
`4e83277c19c4a8643ae6cf15e45a43af42c5006cdd6aeab4d9c8bd09082c621e`. The owner strict build passes in 13.21 seconds
with log SHA-256 `bd758650d4960913fda60bf4c9951ff708f21383c8cb4a75e7d47696640f0aea`. The current suite has 1,120
registered cases; its complete native and instrumented runs are pending in separate locked execution copies.

The instrumented small-model work probe reaches its declared 600-second limit, retains the blocked native outcome
and leaves its source unchanged. Its eight protected input hashes still match, with binding SHA-256
`f21a26e7f0cca9a6cc504d829d0770a46d69c08654a9c3208549eb98bee83a90`. This contributes timeout-path diagnostics,
not a completed-model claim. The separately successful ordinary 8B proof above remains distinct.

Another instrumented validation process is observed using the same earlier counter tree. The affected attempts and
partial logs are retained as diagnostics; their counters are not qualification evidence. A new fully relocated build
uses the compiler-supported `-fprofile-dir=.../counters/%p`, with atomic updates and a separate launch lock. The 586
production source hashes remain identical. Its runner build log has SHA-256
`88a391c3331590661b79f4209f69785ac3a12c1a93e8884b3d0f9474283013ef`; the harness build log has SHA-256
`cf4e6c7867e91da4296c15e0ca78b0b425612236ec86f59cfbbb02ed5d724611`. A copied version-probe counter/note pair is
successfully parsed by pinned gcov 15.2.0 without diagnostics. No source population, threshold or native execution
permission is reduced to accommodate instrumentation.

The complete isolated native suite with the first five workflow cases passes all 1,120 tests, with zero failed
assertions or unexpected errors. Its full log has SHA-256
`740ecc3d8850ba969a980fb3b080761aee3d0a8424356de0bdcf65c82aaa038b`. The before/after 586-source binding remains
`b7336cf0ea1c1ae184a8dbddab909dff27db88068a6eeca4b8b9b5d04765f3a8`; runner and harness hashes remain
`3769595f488a3045f6c1325aeb8c5e12c795293613ffa08feb3b82034439fe75` and
`fb7aabb47219b79992e0165dcb9d4107814bdb6e8385cf96d4a8b1de46ae71cd`. This is a functional result; quiet CPU
and aggregate release qualification remain open.

Three additional workflow cases exercise bootstrap candidate preservation, recovery of discarded work without
implicit approval, and manual completion with independent checks. All eight workflow cases pass in the private
native harness, with log SHA-256 `80a19f3f0209deea978bf2fa1f9a44bb3a780373f62cf7fc420ef35de79a1d70`.
The manual-completion case retains a failed verification, requires a new passing verification after human repair,
and checks that no model invocation is invented. These tests are now applied to the owner. An intermediate strict
build observed an incomplete concurrent CLI test edit and failed; the subsequent unchanged strict build passes in
132.40 seconds with log SHA-256 `eb8534033ac9e36d6d35c7e97915ab097f3b9639f77d7ffa5ca8c58be1e9a0c5`.
That build precedes the final manual-completion case; its updated owner build and the counter-isolated instrumented
suite remain in progress. No failing receipt or gate has been discarded.

The counter-isolated complete instrumented suite passes all 1,120 cases with zero failed assertions or unexpected
errors; its complete log has SHA-256 `3424c3730ec60d4bd60c0bee20e4ed68e05898e7cc83751608b376017e109b7e`.
The post-run production binding remains `b7336cf0ea1c1ae184a8dbddab909dff27db88068a6eeca4b8b9b5d04765f3a8`.
A separate small driver using the same frozen instrumented library passes all eight current workflow regressions;
its log has SHA-256 `edad50ce0b6281f03c3a112b35006515146e19e256c76e528baef83f3f9bb607` and its binary has SHA-256
`a62e130ed9e38e97c4e076f63d909050b694c0c0cc6e708931b12b49010062da`. The owner strict build including the eighth
workflow case passes in 276.00 seconds, with log SHA-256
`c1404f6adfab102901e8d16f550ec963888136fe5f2157db2b2a1163edf9ecd1`. Current coverage reconciliation remains
pending; neither a 90% result nor a quiet timing result follows from these functional passes.

A further picture-history regression passes, together with all 19 native vision cases. The full group log has
SHA-256 `28605756fc619f9f2e091105dc26548497deb865336460d48163e75c640a3cb7`. Gathered rows match the existing
independent binary64 projector reference. Repeated history performs no duplicate encoding; appended parts retain
order; count overflow, missing images, cancellation and repeated cleanup retain the stated boundaries. The test
supplies vocabulary and embedding metadata through public model dispatch and runs the real projector; it is an
image-processing boundary test, not a text-inference proof. The separate genuine 8B work proof remains distinct.
The new test is applied to the owner, with strict owner compilation and instrumented execution to follow.

The first reconciled counter-isolated current-source measurement covers 133,287/163,675 production lines (81.4339%).
All 586 eligible sources, 386 object notes and 55 process directories are retained. The summary and raw records have
SHA-256 `3534607ff56a19132d596529a6c44b0b5060245277dd7b58b8f32febd47875a3` and
`f6a53378b919e15b3101a506258c119cfda58790d05d91f2a505191f3dd4cb4c`. Specification-only notes with no functions
retain gcov diagnostics; no emitted executable source lines are excluded. This remains below the unchanged 90%
requirement. The complete unchanged numerical conformance population is now running against that same frozen
instrumented engine.

A newer isolated native run reports 1,124/1,125 with one assertion failure in the newly added CLI agent lifecycle
case and no unexpected errors. Its failed log has SHA-256
`c85ca08db80034e0e030de7c3a6e77bf07c07d3f3a345a58dee105f97c34a9ad`. Production source binding remains unchanged.
The generated model's token and actual trace name `list_directory`, which the native tool registry correctly refuses;
the copied test source already names `calculator`. This demonstrates a stale compiled test fixture during concurrent
checkout changes. That binary/source pair cannot qualify the current harness. Preserve its failure and rebuild the
current strict harness before testing the supported calculator fixture. The earlier coherent 1,120-case native and
instrumented results remain separate evidence.

Two source-scoped configuration regressions now pass in the owner without rerunning the complete suite. The first
walks every advertised configuration key and all dynamic task/inference families, requiring help for each and
retaining the known-default boundary; it passes in 0.000103 seconds. The second routes 30 invalid scalar, permission,
profile, task, requirement and automation settings through the native change planner and requires the specific
contract explanation; it passes in 0.031630 seconds. The warnings-as-errors validation build recompiles the changed
framework test unit and links successfully. These cases add current-source functional evidence only: their coverage
has not been measured yet, and neither the existing 81.4339% result nor the 90% gate is changed by assertion.

The separated bootstrap-format suite now adds two source-scoped authority regressions. One covers Markdown headings,
acceptance criteria, fenced examples, open/completed checklists, live/retired decisions, standalone ADR records and
reStructuredText/AsciiDoc completion forms; it passes in 0.000735 seconds. The other covers numbered, quoted and
open-table identifiers, named criteria, discovered facts, implemented front matter, numeric decision registers,
alternative decision sentences and unclosed front matter; after correcting its assertion helper to inspect the
criteria field, it passes in 0.000332 seconds. Each warnings-as-errors incremental build compiled only the separated
test unit and linked in about 11 seconds. An attempted test-only instrumented driver was stopped when GPR dependency
analysis requested a production-unit rebuild; no new coverage result is claimed from that attempt.

Two further native workflow regressions pass through the public command dispatcher. A two-task `/work all` batch
retains both independent verification failures, continues after the first failure, reruns each task exactly once only
after explicit reopening, completes both after repair and invokes nothing for an empty batch; it passes in 0.748919
seconds. A refusal matrix confirms candidate, dependency, cancelled and rejected tasks name the exact acceptance,
dependency, reopen or reconsider action without invoking an agent; it passes in 0.649617 seconds. Warnings-as-errors
incremental builds compile only the separated workflow test unit and link in under 15 seconds. These are functional
coverage additions; their production-line contribution remains intentionally unclaimed until coherent instrumentation.

The freshly built complete isolated native suite passes all 1,127 cases with zero failed assertions or unexpected
errors. Its complete log has SHA-256 `44848189adf48119093e991ec711a724744d92bfe499d1aef668f886e5bfb532`.
The runner and harness remain byte-identical before/after, with SHA-256
`6664d5094c2b74ea543ce95d5bbc02a27a6eb494b5192094a66e59e8b83c3006` and
`b66e6ac9bcc207001f5b6341ebee0c64aa559347920615073b0965c194487658`.
The 586-source binding remains `b7336cf0ea1c1ae184a8dbddab909dff27db88068a6eeca4b8b9b5d04765f3a8`.
The supported calculator lifecycle case also passes independently, with log SHA-256
`9e9192a128cb42ae30357fb52c7c9196324c9480f6373cc2aa3ac8f6c44ee3f0`; its generated model actually names
`calculator`. The stale-binary failure above remains preserved. The strict owner build for the picture case passes
in 303.70 seconds, with log SHA-256 `075e9f6c6553a8f6b6ac933dd101dccc6632d1e09f5630f27fe73bcfebbdeca4`.
This functional pass does not resolve quiet CPU timing or the aggregate release gate.

A ninth workflow case subsequently passes through the actual native headless subprocess, using a deterministic tiny
model. Its done reply cannot bypass the failing independent oracle. After an explicit human repair and approval,
the separate passing verification permits completion; the original failed evidence remains unchanged. Exact replay
returns the same persisted bytes without another inference; a different timeout under the same operation identity is
refused. All nine workflow cases pass, with log SHA-256
`f1eafc677f5a6bcd2007cae50d5983e20ca0a6d2a85e7c039da110233d7422c4`. The applied owner strict build passes in
17.54 seconds, with SHA-256 `3b30d8de5967e9846dd484aa8c42a1e85a6c57ba1fb3119ce00ee8f094b5b471`. This later
case is targeted evidence beyond the preceding complete 1,127-case run. It is not a replacement for the separate
required 8B model proof.

The supplementary instrumented driver passes all nine workflow cases plus the three new framework catalog,
configuration-validation and malformed-command cases. Its nine-case log has SHA-256
`7698f63d4dcf4b3ee1d220db1554857d58691bda0d904ee7c64b2680fe416c66`. The complete 19-case instrumented vision
group passes with log SHA-256 `1e81851b6b86e8629b3b192699ad91110192e8cb2cf8922001783d8b70b477b6`. Supplementary
units have separate object paths; all frozen production note hashes still match. A path audit finds no discarded
aliases for selected physical production sources; the sole other matching filename is the test-only library_surface
unit. Numerical conformance remains in progress; cumulative coverage must be reconciled after all writers finish.

A twelfth workflow regression now covers the permitted automatic-integration path. The fixture explicitly grants
`permission.project.request_integration`, then requires independently checked workspace work to be installed once,
the task to complete, verification evidence to remain, the workspace to settle, and a repeated integration command
to be idempotent. The changed workflow test unit compiles cleanly in the owner. Its focused frozen-source execution
passes 1/1 in 1.098546 seconds. No complete-suite rebuild was requested: a documentation-only change to the shared
CPU specification would otherwise invalidate unrelated Ada dependants. This is targeted functional evidence; the
aggregate production coverage and quiet timing gates remain unchanged.

After all existing counter writers finished, a production-only GNAT 15 reconciliation raises current frozen-source
coverage from 133,287/163,675 (81.4339%) to 134,538/163,675 (82.1983%). It retains all 586 eligible production
sources, 394 production object notes and 81 isolated process directories. Test-only supplementary objects are omitted
because the workflow test unit gained three routines after its earlier counter files; their production counters remain
represented by the separately compiled frozen production notes. The summary, counter manifest and raw gcov records
have SHA-256 `44b60f2c84dba982dca9dd4d2a13b486b2d997be906ca66d7fd7cf875988cec3`,
`5d9c090a550a916299713be380a3cac4c8992994115b2bfd3adea81302f74fc8` and
`a688e6c7a4bc398e57d1246406ed04111dbded1001d8671b67834a5fecf3cf4a`. The frozen production binding remains
`b7336cf0ea1c1ae184a8dbddab909dff27db88068a6eeca4b8b9b5d04765f3a8`. This is a genuine 1,251-line gain but
remains below the unchanged 90% gate; no passing baseline receipt is claimed.

Two further workflow cases validate bulk manual completion and approval across registers. Completion orders
prerequisites first, stops at the first independently failed project check, leaves undecided candidates untouched,
and preserves the failed verification after a human repair and separate passing checks. Ambiguous numeric approval
changes no standing; task-scoped rejection leaves requirements pending; global approval retains explicit rejection
until reconsideration. Neither path invokes an agent or fabricates verification. All 11 privately staged workflow
cases pass, with log SHA-256 `207da040f8d63e8c5c8720c65ee242547a2f9dc6caca3c49913613b8c9dd0c58`.

The applied changes preserve the concurrent batch-work, refusal-message and automatic-integration additions.
The merged 14-case native group passes with log SHA-256
`e5c52b9476e5ee1fb2c3bceae6dba4ab91131acb97dfdcc4b219f0a9e975dccc`. Its strict owner build passes in 26.84 seconds,
with log SHA-256 `ea710266958da1431654cd4325fe1bec009bbd3856af7873adb98d0bc64a084f`.
The separate 14-case instrumented group also passes, using its own object tree and the unchanged frozen production
library. Current cumulative coverage remains unqualified until the full conformance run and final reconciliation
finish. The final-source performance probe is being built with the frozen comparison's release engine configuration;
no timing samples are collected while competing validation work is active.

The actual terminal-form regression passes: a task-approval command pasted into the title field is refused without
executing it, cancelling a required field creates nothing, and valid entry preserves the chosen kind, title, notes
and candidate standing. Configuration, source and invocation history remain unchanged. The individual native log
has SHA-256 88276f36d2b38832434b3e7e91e56e26b6a1412b465f7f26c38dcb3ba488780a. All 15 staged workflow cases
pass with log SHA-256 c1303069925fa963188ef547f9bced18fab71d0e7dc7b5bbc2d6677846f438f1.

The current merged 16-case group also includes the permission-boundary diagnostics. Strict compilation found two
malformed Ada string literals in that concurrent addition; only their quote syntax was corrected. The strict build
then passes in 15.35 seconds, with log SHA-256 8623387d23fd77a8b78efbfa030d376609af79430f5923a9ccf173ffd5d3ae35.
All 16 native cases pass with log SHA-256 8ddaab953a3540db549fd042c920ae40c1f8063a4238a064ac14650ff57703e9.
All 16 instrumented cases pass too, using the existing source-bound test executable for terminal helper mode; the
complete log has SHA-256 3b7d083e4bd412de3ccf443f86a67b57cf66625e2be4d4baa753dc2c7b1370df.

A further source-evidence regression exposes an actual manual-completion defect. The independent verification is
recorded in generation zero; the completion transaction moves the task to generation one and retains that exact
receipt, but applicability immediately rejects it as belonging to an earlier attempt. The failed baseline logs and
original records are retained. The private repair recognizes only the passing receipt explicitly retained by the
completed manual handover, across exactly one generation. All repository, definition, configuration, environment,
tool and authority checks still run. It does not rewrite a receipt or change execution generation advancement.

The strengthened private regression passes, with log SHA-256
3f3a1e6b580d4d0c1d7d6a65cc90f8f7dd5109a7b79b8996db8dec215a07fb88. It rejects an unlinked passing receipt from
the same old generation, invalidates the accepted receipt after source changes, blocks gates after a current failed
recheck, rejects the preceding handover after reopening, and preserves earlier pass/failure records after repair.
The full current framework and workflow groups are being run before production application. P12-B016 remains open.

The final-source performance probe builds with SHA-256 8d68b123d2503edbf661b9d218e6e8fe2043ab3ad7b616ccfb60d46f2c7563ec.
Actual compiler argument records for generation, Llama, kernels and the CPU backend match the frozen historical arm;
the comparison record has SHA-256 1c72a44bd524c553b249fd45941f129787aa95f2ec0393e8c41915e3abe596e2. No timing
samples have been collected during active validation. This build remains bound to the earlier b733 production
snapshot; any accepted production repair requires a fresh final-source build and audit before measurement.

The focused manual-handover repair passes all 168 current framework cases and all 17 workflow cases before
production application. Their logs have SHA-256 6cf020b5447c20ccba02ba7e8f898c8155d9569a24c100c6e115ae1dd7e3f2ff
and 5b0196ebab29ac1bbd35c00b78eba3e23254b79fabc87062476eb402b35edc40. The applied owner strict build passes in
44.61 seconds, with log SHA-256 4abad6481d2cf73141cb7757818edbbba2a448abe48968f8101e7f8ce56a7bf9. The public
CLI/schema and execution-generation advancement remain unchanged; the README explains the accepted receipt's
source binding and retained history.

A fresh complete native run of the repaired source passes all 1,139 tests, with zero failed assertions or unexpected
errors. Its complete log has SHA-256 0c3a9d450a447b3bc3fb004eb5a49525337dafe62e0bcc112b1cb2252dc67c81.
Runner and harness remain unchanged before/after, with SHA-256
c1f3f9c2e6fa734166b7bded57504280b9df82e50fdc51a4689aa2e2623de273 and
3c3d919477320f554d561bdfbb4d54c359b0d35259a065cc4c87f27b9ece6de7. All 586 production source hashes match
the owner and the before-run binding d8d56200cee071a3595b64be536c4ebe360491ba24d150c39d947dfbea088fe1.
P12-B016 is repaired. This functional pass does not resolve quiet CPU timing or the aggregate release gate.

A fresh isolated coverage build now targets this repaired source with the same 586-source population, compiler
coverage flags and 90% requirement. Earlier b733 counters remain tied to their original source; their complete
numerical sweep is allowed to finish and cannot certify the repaired source. The repaired performance probe also
rebuilds, with SHA-256 ff7f13e132a489304449d5da5980341f416d1fbba246a8981efc17050c8ff9cd; its actual four
engine compiler argument records still match the historical comparison. No performance samples are collected
during competing validation. A no-op systemd probe successfully enforces the declared 4 GiB memory, zero-swap
and 180-second process envelope; this is environment validation, not a model measurement.

The repaired-source coverage root and test builds both pass. Their logs have SHA-256
82cf7ed9e81ac6606dd31ec476bb3db1f72cb77d1142eeba035fdaaca690d3cf and
eb59597b17569562479b644eac50424d803628d871ccbd658732ca947e068a9f. The isolated suite uses runner
616233602f2283572c56024539e5547275d00b946a71b5dd63ad5769549070d3 and harness
5917b6cf5be9a97cf9fa5c870fb12eddc1a99960515cd13031e7aa3a4a64bfcd. Its first launch failed before tests
because a disposable fixture directory was absent; that log is retained, the directory is created, and the complete
suite is running. No coverage percentage is claimed before reconciliation.

Two additional command regressions pass with all 19 workflow cases. They check reopened intent revisions and links
across all three registers, unchanged stored authority after refused commands, atomic configuration changes,
idempotency, preserved execution policy and accepted rulings over CONFIG. The complete workflow log has SHA-256
2d44564274e084df05dad474c485582dcca5e333bf051870a58c5c70485cac02. The owner strict build passes in 22.26 seconds,
with log SHA-256 3b4425f58ebcb4cd958ad0c40141ef1cbf9c77f29aca7e7f9b749f93cb48d9e1. Production source binding
remains d8d56200cee071a3595b64be536c4ebe360491ba24d150c39d947dfbea088fe1; the isolated coverage driver imports
those same frozen objects and adds only its own test units.

The matched benchmark audit detects that 18 dependency archives have changed since the original historical link.
That original executable is preserved. Both unchanged engine arms are now linked against the same 19 recorded
archives without forcing a library rebuild; archive hashes remain identical across both links. The common manifest
has SHA-256 668925813362bae9339df79a670508eaf7e450f99e4ca22119726ab626c171a8. The newly linked historical probe
has SHA-256 eeacd964eb8e0a7c01d32f930609450b25cae9dd3dd1f49068e4abe8bce4fc08; the candidate remains
ff7f13e132a489304449d5da5980341f416d1fbba246a8981efc17050c8ff9cd. Historical source matches its archive
(inventory SHA-256 6fa9ab4c3f996d2a1e1c49a3758daac0d8a56bcba0aec8333f93b7f36b20f6eb), both probe sources
match, and the four recorded engine compiler arguments still match. No performance samples have been collected;
the 28-run protocol, separate batch gates and host-load requirements remain unchanged.

The repaired-source instrumented suite completes with all 1,139 cases passing and zero unexpected errors or failed
assertions. Its log has SHA-256 ea7c0211487afbda9f89034c0f94dba655a065b7155b67ad405ecfd9a61dc62c. Production
and binary identities remain unchanged. The separate 19-case workflow run passes, followed by one additional
task-refusal case checking exact stored authority across invalid commands, blocking, cancellation and reconsideration.
That additional instrumented log has SHA-256 6a8aa8678d6cf25774fd41843c0b3e2ca85be66c4bf111f814dde2c719cebdc3.

Reconciliation retains all 586 eligible sources and reports 135,344/163,687 emitted lines, or 82.6846%. The 90%
requirement remains unmet. An explicit checked merge records empty PID directories without passing them to gcov-tool,
requires each merge destination to exist and checks that every admitted object file survives the merge. It reproduces
the initial reconciliation's exact line counts; no source or emitted line is removed. The checked summary and raw
gcov archive have SHA-256 4e1566598621ab5eeff23002d37f4994f223af586b8d9bbbe0a2f607c9b18585 and
27193d3ea4f8a0577786ef1b792efd01b7648801c9deabf26fa6f70a50f354ff. The initial empty-directory diagnostics
remain retained. Complete numerical conformance in this repaired-source campaign remains pending.

The earlier b733 sweep completes all 227,688 sequences and 6,056,520 logits with zero values outside tolerance,
unlearned outcomes or refusals. Its log has SHA-256 aae337fe3ab67dc5bee04bf76bb8e5f5ea6178c6d98089aa854dbf62a38a2e88.
Its separate completed reconciliation is 135,061/163,675 lines (82.5178%), with summary SHA-256
c8cc66ece58536d6e63c0d3b1f2388527bbc1307a567cb7c8363cfe93f2fd5eb. Historical test-object checksum diagnostics
are retained; no historical counter is admitted to the repaired-source campaign.

All 21 native workflow cases now pass, including document candidate revision, withdrawal, reintroduction, explicit
human rejection, approved document relocation and missing approved sources. The log has SHA-256
6e7b377bc5e30a63d1b22d3dd9b5c185c18202299b0c5c6b7395fe39c90a4b9d. The optional local Vulkan integer-product
test initially fails while constructing its deliberate NaN input under strict validity checking. A narrow test-only
block permits that fixture assignment; the device call and all existing refusal/output-preservation assertions keep
their checks. The complete native case then passes, log SHA-256
94011289d53f854933ea329112c62d168a3945908ad503e725ea77ccd757b044. No production code, gate or tolerance changes.
The owner strict build passes in 63.94 seconds, log SHA-256
7464b28dac895e9c1251edc5eb67a53c665c42fb7f75ab6e906f22307fc2e6d2.

Separate instrumented document-lifecycle and optional Vulkan cases also pass, with logs SHA-256
a4022b2160cbcc3991be7904677c40cb741195cd97ee9041a72e43367b445606 and
976b43b5cddda5d493c5905905ba708652f714a057b4ee119391a2159f215ea9. Every frozen production note remains
unchanged. These additional counters await the next reconciliation. The local Vulkan correctness test is not a
claim of production GPU performance. Quiet CPU timing, the frozen paired performance protocol and aggregate native
release receipts remain open.

A source-by-source comparison between the completed b733 campaign and repaired d8 campaign finds exactly one changed
production file: `src/library/model_runner-framework-verification.adb`. The other 585 of 586 eligible production
files are byte-identical and retain their prior line evidence; the changed body uses repaired-source evidence only.
The resulting differential union covers 135,638/163,687 emitted production lines (82.8642%), leaving 11,681 lines
to the unchanged 90% requirement. Its per-file receipt has SHA-256
`c10b6002b84444637750b37b397a0cc2d457f9e26c1c74543b8bb28d4e507c6d`. This avoids rerunning the completed
227,688-sequence conformance campaign for unchanged files and does not claim that the coverage gate passes.

The two already-completed document-lifecycle and optional Vulkan counter directories were written after that
snapshot froze; no test was rerun. A new counter-only reconciliation covers 135,532/163,687 repaired-source lines,
with summary SHA-256 `e73b02bcc450a267cb08587a36f5b54c6ae4110ef8ea3ae3db75bc89d064edb4`. Applying the same one-file
differential rule yields 135,826/163,687 lines (82.9791%), leaving 11,493 lines to 90%. The updated per-file receipt
has SHA-256 `589bc2a6f6fedd0deec1149167106357c5d5f82bf5e4b0a031cb48c7c39fec09`; the prior receipt remains retained.

The existing task-refusal regression is extended with missing operands, state names used as task identifiers,
invalid list filters and unsupported field append/remove syntax. Its changed parent unit compiles. Two attempted
incremental relinks were stopped as soon as their generated profiles expanded into broad dependency recompilation;
the new assertions have not been executed and contribute no claimed coverage. They are deferred to the single final
consolidated build rather than triggering another repository-wide rebuild.

The frozen 28-sample `no_adapter` protocol was launched only after its complete source, binary, dependency, model and
prompt identity checks passed. The sandboxed attempt could not reach the user service manager; three authorized
fresh-directory attempts then stopped before collecting any sample when the protocol's quiet-host guard found,
respectively, compiler work, an unrelated 35B-model benchmark, and concurrent native-work/Qwen4 builds. All failed
directories are retained and no performance claim is made. Measurement remains deferred until the guard observes an
actually quiet host; its load rule, two-batch design, 1.05 gates and resource envelope are unchanged.

A portable test is staged for the sole wholly uncovered POSIX synchronous-I/O cancellation fallback. On hosts that
advertise no cancellation support it requires registration, cancellation and post-release cancellation to refuse;
supported hosts remain under their native platform qualification. It has not been built or executed and contributes
no coverage claim before the consolidated test build.

After all staged test-only edits, a fresh SHA-256 check against the repaired campaign manifest confirms that all 586
production sources are still byte-identical to binding
`d8d56200cee071a3595b64be536c4ebe360491ba24d150c39d947dfbea088fe1`. The edits therefore do not invalidate the
retained production evidence or turn the one-file differential into a repository-wide requalification.

The consolidated owner validation build compiled the four changed test parents with GNAT 15 validation,
warnings-as-errors and the 120-column policy, linked all harnesses and passed in 112.14 seconds; its log has SHA-256
`9b0b6a682609746130291750b0dc9905547fc97e5ff66166f9cfa1962273be14`. The first targeted workflow execution passed
23 of 24 cases and exposed a test-contract error: `/task accept` and `/task reject` without an identifier are valid
read-only decision listings, while `/task step`, `/task kept`, `/task plan` and `/task derive` are also valid read-only
operations in that fixture. The regression now checks their unchanged authority without requiring an error code.

The corrected refusal matrix then exposed a production defect: `/task audit TASK-001 unexpected` treated the whole
operand tail as a task name, printed an uncoded pseudo-audit and returned success. The task dispatcher now rejects the
extra operand with `CLI_Unexpected_Operand`. Only `src/library/model_runner-cli-tasks.adb` differs from the repaired
`d8d5...` production manifest; the other 585 files still match that manifest. Its isolated owner rebuild compiled only
that body, rebound the runner and harness, and passed. The corrected refusal case passes 1/1 in 6.21 seconds.

The expanded configuration test corrected two invalid expectations: an external `scalar.work.agent` is deliberately
out of scope, and `off` is a migration removal only when that legacy field exists. Both are now required refusals in a
fresh project. The unreadable-Alire-manifest case likewise requires the documented nonzero I/O refusal rather than the
usage-error exit code. The final strict build of the two corrected parents passes in 114.80 seconds. Current targeted
results pass for configuration validation 1/1, intent command lifecycle 1/1, shipped/existing-project initialization
1/1, the POSIX I/O-cancellation fallback 1/1, and the corrected task-refusal lifecycle 1/1. A current instrumented
receipt for the changed task body and a final aggregate suite remain required before any release claim.

The paired-performance candidate was refreshed without recompiling the inference engine or any dependency. The
first one-unit attempt selected the host GNAT 13 compiler and retained its compiler-crash diagnostic; the same exact
`model_runner-cli-tasks.adb` body then compiled successfully through the pinned GNAT 15 toolchain, followed only by
the probe bind/link. The refreshed candidate binary has SHA-256
`40d301bea50697d63cb5674b2a8fabed44e43fdcbdf142091940bd39ed258e8b`; its complete 586-source binding has SHA-256
`f23f20f4e4a2a3c1e2f1ebfe5d193f56db2d9efc9ec00aa1473fbe752635af3d`, and the changed body matches the owner at
`92df9608cba24b3f2b681fbb830c9ac0f40ee46affab6462ea7db4a6c69319b6`. The historical binary, dependency set,
model, prompt, paired design, resource envelope and 1.05 gates remain frozen. No sample is claimed until host CPU
activity settles and the quiet-host guard admits the current-source campaign.

Current-source coverage for that one changed body was then produced without rerunning the suite. The pre-change
source, ALI, coverage notes and object were copied with recorded hashes; GNAT 15 compiled only
`model_runner-cli-tasks.adb`, the owning test parent compiled once, and the exact refusal regression passed 1/1 with
zero failed assertions or unexpected errors in 9.14 seconds. A project relink that began expanding into dependency
compilation was stopped; the final targeted executable instead uses the preserved binder closure and library archives
with only those two new objects. The resulting exact-source gcov record covers all four new emitted lines (counts 3,
1, 1 and 1 at lines 6408--6411). The receipt has SHA-256
`809c13898e0d85f0fadd2abf2ba041a3f6ccd76e9514dabd487ea6df398b234f`. This proves the changed branch only; it does
not replace the retained 585-file evidence or claim that aggregate coverage or the release gate passes.

The refreshed performance protocol reached a genuinely idle host and passed its complete source, binary,
dependency, model and prompt identity checks. Before sample 1, its guard detected a concurrently started Qwen4 test
process (PID 3947689, with a live model-runner child) and stopped the fresh output directory with zero samples. The
failure receipt is retained at `/tmp/phase12-no-adapter-run-20261204-5`; no retry, exclusion or performance claim is
made while that exact external process remains live.

Two strict nonfinite-input failures were found by enabling the existing real local Vulkan oracle cases. The first
raised a validity exception while iterating a nonfinite route share in `Backend.Device`; after that repair, the
second raised the same exception while reading a nonfinite vector element in `Platform.Device.Products.Run`.
Both guards now call the existing raw-array `Kernels.All_Finite` classifier before scalar reads. Output refusal,
resource release, arithmetic, public APIs and tolerances retain their existing contracts. No production validity,
bounds or range check was disabled.

Only deliberate invalid fixture construction uses narrow test-local validity suppression. The expanded mixture
regression checks quiet/signalling NaN and positive/negative infinity in every shifted route-share lane and every
source-input lane, with finite independent inputs for each case and unchanged sentinel outputs on refusal. All four
optional Vulkan oracle cases pass, log SHA-256 `91b063656440dad6f3982ed23b0949b9163c59e2f43c09047209570e040f60a6`.
All 67 native Inkling cases pass with the real local Vulkan path enabled, log SHA-256
`e6ca0433290e237a099b624f1e9113396d75fb985643ea3e3568d391da1d4fa7`.
The owner strict validation build passes in 168.12 seconds, log SHA-256
`e65eb9836fbc7ff82982216081de6ac89d28c3d3fca2f91a766e5b3fc06aeb28`.

The applied source hashes are `0e3888a093a893cc97569695971e5bd70e4e917ca98af3b2b302d9486958f0f8`
(`model_runner-backend-device.adb`) and `77101d2a113028e26a77a023d1ed61bd3aef5a501e6c95d8eb5bb30caaa5aa1d`
(`model_runner-platform-device-products-run.adb`). The existing CLI audit-operand repair remains intact. The fresh
586-source binding is `45e2bed38a448ca826a220dbd66928701fb2451efdd9f2a2ef4fa5d2e6159b17`.
A complete frozen current-source suite and a fresh isolated coverage build have started; no passing result is claimed
for them yet. The earlier 82.98% differential measurement is retained for its own source generation, rather than
retagged as coverage of these changed bodies. The coverage requirement and quiet-host timing/performance gates remain open.

The owner workflow group also now includes the validated permission-upper-bound regression. Its 25-case private
native run passes, log SHA-256 `8397a49775fb7675454d5d16b349f9c92c39845d7afefaf104338f5bfae54203`.
The separate instrumented permission-boundary case passes 1/1 in 3.08 seconds in a new test-driver namespace.
Those counters and the previously passed repository/init/Git/Vulkan counters await reconciliation; no new percentage
is inferred from individual passing tests.

The first complete suite for source binding `45e2...` stalls: its parent consumes no additional CPU for more than ten
minutes while three fake MCP helper trees remain alive. The owned suite and its own helpers are stopped after the
process tree is retained in `/tmp/phase12-native-latest.n1fqGx/stalled-suite-termination.json`; unrelated jobs are left
untouched. This is a failed/incomplete run, not a passing full suite or quiet timing result. Attaching a debugger is
refused by the host's ptrace policy. In a separate fixture directory, the same command/hooks case passes alone under
a parent debugger in 29.60 seconds; a complete reproduction under that debugger is now running to expose the
interaction. The existing strict build and 67-case device/numerical result do not establish an aggregate suite pass.

Fresh current-source coverage root and harness builds both pass, logs SHA-256
`8eb62d6ac68a03e2a251941a5e063f576150e91ef5b656cc80690b4ad2cb4e57` and
`eb59597b17569562479b644eac50424d803628d871ccbd658732ca947e068a9f`. Its instrumented native Inkling/Vulkan group
is running in a separate execution copy; no current-source percentage is claimed before reconciliation.

The paired-performance candidate is refreshed from the actual current bodies and inlining caller. Its binary has
SHA-256 `698d36c520700f6b7f33a5bc021d90c088332875d396b8bde042836d5145ec1d`. All 19 common dependency archives remain
unchanged before/after compilation and bind/link. The four recorded engine compiler-argument lists still match the
historical arm exactly (receipt SHA-256 `1c72a44bd524c553b249fd45941f129787aa95f2ec0393e8c41915e3abe596e2`). A new
launcher binds this candidate to all 586 current sources; only its source/binary identity pins change. The frozen
28-run design, per-batch 1.05 gates, model/prompt identities, resource envelope and quiet-host guard remain intact.
No performance sample is admitted during the active tests, builds or other host work.

The completed prior-source counter reconciliation includes the passed repository views, initialization, Git status,
GSQ products/input-cache/experts and permission-boundary cases. Its repaired-only result is 135,798/163,687 lines
(82.9620%), summary SHA-256 `2b3e6a4e8299a043a3cda73b45244bb661cb4d6b28e51f6d9a8997da9b971736`.
The differential union checks actual emitted-line identities as well as file SHA-256 equality for every retained
unchanged file. It covers 136,092/163,687 lines (83.1416%), summary SHA-256
`bf84d8be864a81b4064528c0ff9391cc2590c60b84fbb85d02d8281bd6dee92b`. All 586 sources remain included. The
pre-change CLI source retained alongside its original ALI/object/notes is verified against the prior manifest;
all frozen production notes remain unchanged. This receipt belongs to d8 and does not qualify the later three
changed CLI/device bodies or meet the unchanged 90% requirement.

A further public-command regression checks mixed batch component reassignment: candidate and accepted movable
work change home without approval changes; rejected work, requirement-owned work and a checked active workspace
stay intact. Both task revisions journal two events in one transaction. Other allocators, configuration, authored
intent, results and invocation/verification/workspace records remain exact; no-op/refused commands leave authored
authority unchanged. Rebuildable indexes and event-consumer cursors may refresh from preceding work, as their public
contract allows. Initial fixture mistakes in confirmation, component-qualified IDs and derivation ordering remain
recorded separately. The complete 26-case native workflow group passes, log SHA-256
`cbe4bd381d8f6c6c61abc6b9181740abc3eecb4230f9aff22dfadebaeb99cdc5`; its new test body has SHA-256
`d1da6430327730cbcf5a575460aa33631bdf49bfc8191db2ced4a47f54d7ba83`. The case is applied to the owner; owner test
validation is running. Production source binding remains `45e2...`.

The current standard complete suite passes 1,149/1,149 with zero failed assertions or unexpected errors and exit 0.
Its log has SHA-256 `3066b466198850fe9f065b440b764ae85897ce0427bf2d4468000d3ae1803d2b`. All 586 production source
hashes remain at `45e2...` before/after, and both frozen executable hashes remain exact. The runner is
`a2a264baf2532eb36e4a267b6cacaea29f3e0a38178e87efc3744f47baee05c1`; the current 26-workflow harness is
`0f32b8ca909a8bebbd5cfaa647a01a707aea590217453f0f920d188a2753236e`. This functional run overlaps instrumented
and debugger work; its 293.75 user plus 65.75 system CPU-seconds are diagnostic and do not qualify the unchanged
140-second quiet-host bound. The owner test validation also passes in 25.59 seconds, log SHA-256
`50c3ae532a3457e008182137b845f0df3e01aa1af11fda8741ae7e4c4b0257a9`.

The Vulkan-enabled complete debugger reproduction finishes with the MCP case passing. It reports 1,147/1,148,
with its sole error caused by the temporary reproduction lacking the root build-metadata directory required by the
stack-frame test. The complete log, including this setup error, has SHA-256
`b9171e17de1aa82eecc043b7be4216a05aad9629b320f7d7e2eab47fa6a3f4aa`. The earlier stalled run remains retained;
this debugger control does not explain that intermittent failure or turn its terminated run into a pass.

The current-source instrumented native Inkling group passes all 67 cases, including actual Vulkan oracle paths,
log SHA-256 `a66a55ad86a92f9bdb33c122e8bbd79089907d4813004607c0556cecfcd47323`. All 25 cases in its frozen workflow
harness pass, log SHA-256 `842b0132247e3b39231cd790faa703df679ced3135912701c533ebcde61bfb5f`; the separately added
26th case also passes 1/1. The existing product equivalence and quantized integer-walk cases pass under instrumentation.
Their test counters confirm actual device entry and computation, including one skipped software entry and one opened
nonsoftware entry, rather than an empty inventory pass. These are correctness results, without a GPU performance claim.
The first partial current counter receipt includes all 163,690 eligible emitted lines; the additional workflow/device
counters and full CLI group await reconciliation. No aggregate current-source coverage pass is claimed.

The completed counter-only reconciliation compares both archived gcov datasets across all 586 eligible sources. It
proves that exactly three production bodies changed between bindings `d8d562...` and `45e2...`; byte-identical files
retain only execution on identical emitted-line sets, while the three changed bodies carry coverage solely through
byte-identical lines outside their validated hunks. Every new CLI/device guard line requires and has current
instrumented execution. Existing focused counters add coverage without rerunning a build or test. The resulting exact
current emitted-line universe initially covered 136,456/163,690 lines (83.362453%). Substituting the already-completed
CLI/workflow counter merge raises the reconciled result to 136,710/163,690 (83.517625%), leaving 10,611 lines to the
unchanged 90% gate. The final receipt SHA-256 is
`10e288556f39d1f7d1b7d8928867484fda3e099269c550b8e3186b5f96f64cf1`.

Three previously unmeasured changed test paths then ran individually against the frozen instrumented `45e2...`
binary: total configuration validation, intent-command refusal preservation and the POSIX unsupported-I/O-cancellation
fallback all pass 1/1. Their isolated GNAT 15 receipt covers 10,151/163,690 lines and completes all nine emitted lines
of the POSIX fallback; its summary and raw archive SHA-256 values are
`b32eb84c7ec22ec5f85798fbcfbc36b2baa4175207c67ca8a4ba4766b5509275` and
`1876c473ba319d0fb3c6e6867e61b192ab2ccda0e356ba7dd3a10875c8b4bce6`. Exact union adds 160 unique lines,
raising current coverage to 136,870/163,690 (83.615371%) and leaving 10,451 lines. The updated union receipt SHA-256
is `41ff5fe478db4956e1be43e9a57cbc14cf0bb70c58de6a236beac7b23e05455a`.

Two further source-scoped workflow expansions avoid an aggregate-suite rerun. The task-refusal case now exercises
valid list filters across candidate, ready, accepted, blocked, cancelled and rejected states, multiword state aliases,
parent filters and the explicit cancelled/rejected-child summary; it passes alone 1/1. The permission-boundary case
now proves that `run_checks` and `delegate` normalize to `run_tests` and `create_children`, while suggestion-only
spellings remain non-mutating; it also passes alone 1/1. Their test-body SHA-256 values are
`8382ce21a4cd5da71f26b494f793c5e998666023b0d3c87a865a57d127b1066d` and
`2312f6f8b16cf5671ce56ec41658382f60472bdf42ca8be6d2d233082103e6a9`. Only the changed workflow parent was
incrementally compiled for these runs. Coverage remains at the last reconciled receipt until the focused cases are
included in one later consolidated counter merge.

The first admitted exact-`45e2...` device-guard performance attempt completed 23 of 28 fixed matched samples with
the required output digest and resource envelope, then the unchanged quiet-host guard rejected it when an unrelated
`gprbuild`/`gnat1` pair began compiling another isolated CLI task body. The failed receipt is retained at
`/tmp/phase12-no-adapter-run-20261204-8/failed.json`; elapsed time was 142.86 seconds and the last accepted sample was
`b2-p5-after`. No partial paired-ratio result is claimed and the campaign is not repeatedly restarted while concurrent
owner work remains possible. P12-B015 therefore stays open for one genuinely uninterrupted quiet window.

Validation now has a shared host-admission contract at `/tmp/phase12-shared-host-validation-contract.md`.
`/tmp/phase12-with-host-lock.pl shared COMMAND...` holds a shared lock for builds, tests, audits and source mutations;
`exclusive` holds it for quiet admission plus an entire frozen measurement. Existing launchers must be invoked through
the wrapper to participate; it does not automatically alter them or relax their host-load guard. This addresses the
observed collision between a concurrent measurement and a private compiler. All interrupted samples remain failed.

A newly reproduced CLI defect remains private pending validation: `/task context TASK-001 profile=absent` silently
uses the default context profile because parsed settings are separated from positional operands. The focused repair
reads the existing typed input and rejects unknown or empty settings; its positive regression also requires the named
profile's own token budget. The owner source remains unchanged at `45e2...`; a later accepted repair requires fresh
source-bound coverage and performance inputs. Earlier `45e2...` samples cannot be relabelled for that new body.

The new task-inspection regression exposes an explicit-profile bug: `/task context TASK-001 profile=absent`
incorrectly creates a context using the default model profile. Parsed `NAME=VALUE` settings are stored separately
from positional operands, but `Show_Context.Profile_Typed` reads only the positional suffix. The isolated repair
uses the existing typed input before the legacy direct-request suffix and rejects unsupported or empty context
settings. Its strengthened positive check requires the explicitly configured profile's 2,300-token budget;
unknown, empty and unsupported settings must refuse without creating another manifest or changing task/evidence
standing. Early lifecycle checks pass after the isolated fix; the complete lifecycle remains under validation.
Owner source stays at `45e2...` until the focused repair is accepted. No old measurement is relabelled for this body.

The copied current production tree has exactly one source difference from the owner, the task body. Its source
manifest has SHA-256 `956ca60d3be5c67535d65d482494a448f541822fa738411ba1f14c0f59fddfa2`; the private task body has
SHA-256 `4f25091ee28206a8ba983be973e814bc2adf1715c436d57a090d28c7fa33f372`. The native compilation passes.
The first later fixture failure was an over-specific assertion that every audit printout repeats the task ID;
a blocked task validly prints its definition revision and history without that ID. The fixture now checks the
actual audit header and retains all primary-record, source, invocation and verification preservation assertions.

Shared host admission is documented in `/tmp/phase12-shared-host-validation-contract.md`: builds/tests/audits and
source changes take a shared `/tmp/phase12-baseline-host.lock`; quiet admission plus a complete frozen timing run
requires exclusive ownership. `/tmp/phase12-with-host-lock.pl` wraps an argument vector in that cooperative lock.
Existing launchers must be invoked through it; the quiet-host guard, resources, sample design and gates stay unchanged.

The context-profile repair is now applied to the owner as the only production change after binding `45e2...`.
GNAT 15 incrementally compiled only `model_runner-cli-tasks.adb`, and the exact task-refusal/context regression passes
1/1 with zero failed assertions or unexpected errors. The accepted body has SHA-256
`4f25091ee28206a8ba983be973e814bc2adf1715c436d57a090d28c7fa33f372`; its strengthened test body has SHA-256
`8382ce21a4cd5da71f26b494f793c5e998666023b0d3c87a865a57d127b1066d`. All 586 owner production sources match the
refreshed manifest, whose SHA-256 is `956ca60d3be5c67535d65d482494a448f541822fa738411ba1f14c0f59fddfa2`.
No aggregate suite or coverage campaign was rerun for this one-file delta, and the earlier `45e2...` receipts remain
retained under their original binding rather than relabelled. Changed-line coverage is deferred to the single final
consolidated counter merge.

The paired no-adapter campaign is refreshed for binding `956ca6...` without rebuilding or changing either inference
probe: `model_runner-cli-tasks.adb` is not linked into that probe. A separate frozen source copy and manifest contain
all 586 current owner hashes with zero mismatches; the candidate binary remains
`698d36c520700f6b7f33a5bc021d90c088332875d396b8bde042836d5145ec1d`, and the 19-archive dependency manifest is
unchanged. The updated launcher has SHA-256
`fc8bcd20a4e364b33c36d68ccf78a28ae4f646e7172ad16bc5eef13973e71b7c` and passes Perl syntax validation. No
performance sample was started during this refresh; the unchanged 28-run/two-batch/1.05 protocol still requires one
quiet admitted execution.

The first `956ca6...` campaign admission stopped before sample 1 when an unrelated eight-thread `tests-base` process
(PID 4189989) began a Qwen4-35B CPU speed run after the initial host observation. The zero-sample failure receipt is
retained at `/tmp/phase12-no-adapter-run-20261204-9/failed.json`; elapsed time was 0.042 seconds. It supplies no
performance result and is not retried while that external measurement owns the host.

The new inspection lifecycle case passes against exact production binding `956ca6...` in the isolated native harness.
It checks primary-record, source-byte and invocation preservation across candidate, dependency-blocked, operator-blocked,
accepted, workspace-verified, integrated, stale-source, explicitly failed verification, reopened, rejected/reconsidered,
cancelled and parent/child states. A configured small profile must use its own 2,300-token budget; absent/empty/unknown
settings and extra operands refuse without new manifests. An explicitly started second attempt makes the earlier receipt
`Stale_Generation`; reopening itself performs no agent call. Cancelling a parent leaves each child's approval intact,
consistent with the existing CLI contract. Historical passing and failed records remain byte-identical.
The private all-27 run passes this new case in 29.256356 seconds, while two existing subprocess cases fail to launch
because this custom directory has neither `../bin/model_runner` nor `bin/tests`. That run is retained as 25/27, not
represented as a complete pass. Only the new child and registration were applied to the owner; existing concurrent
refusal and permission expansions were preserved. The owner's normal strict test harness is now building, after which
its ordinary working-directory layout supplies both required executables for the all-27 check.

That owner workflow run now passes all 27/27 cases with zero failed assertions or unexpected errors. Its log has
SHA-256 `5c56644d21e0533ada25a4a193e4c505c360a9b158409784c1c2f878f00c43ca`; the preceding strict owner test build log
has SHA-256 `85a541afc7bcfe0bac06b336e8075e26e58814da10b0ab6a8de16ec26a121111`. This is the complete workflow group, not
an aggregate-suite or coverage claim.

The normal owner strict validation build passes in 53.82 seconds; its log SHA-256 is
`85a541afc7bcfe0bac06b336e8075e26e58814da10b0ab6a8de16ec26a121111`. The complete workflow group passes **27/27**,
with zero failed assertions or unexpected errors, using the normal native subprocess layout; log SHA-256
`5c56644d21e0533ada25a4a193e4c505c360a9b158409784c1c2f878f00c43ca`. The new inspection case passes in 6.240847
seconds. Its body SHA-256 is `7656ea83baad304c2192b05eb379bb55655ec83cbb28048d91a5237ae48e632c`.
The resulting native runner and test harness SHA-256 values are respectively
`dd1d271e895fe6db5c6b71209e9106f2a9f917960c0dc2817851ca57210fa816` and
`904e9b2300670f5635fdb4dfae539c39c37425abdedc41c3405c0ecc82e00919`.
All 586 current production hashes still match binding `956ca60d3be5c67535d65d482494a448f541822fa738411ba1f14c0f59fddfa2`.
The earlier private-directory 25/27 run remains failed and separate. No aggregate coverage or timing pass follows from
this focused workflow result. A new isolated namespace instruments only the changed CLI task handler, leaving every
older source, binary, coverage note and counter tree intact.

The one-file context-profile delta now has source-scoped branch evidence without rerunning the aggregate suite. The
inspection fixture directly calls the public task request API with the legacy empty `profile=` suffix, requires refusal,
and preserves the surrounding task/evidence snapshot. That exact case passes **1/1**, with zero failed assertions or
unexpected errors; its current body SHA-256 is
`e8c87206017f347fb8e396068b6a1ca7cf84511f19cd267536f32fb270a8d145`. The focused GNAT 15 counter records the
previously unexecuted compatibility condition at source line 4404 with count 24. Its gcov JSON receipt is
`/tmp/phase12-context-handler-coverage/direct-empty-profile-extract/model_runner-cli-tasks.gcov.json.gz`, SHA-256
`e06abe0ae7b50937bb30223031f8f275e55c39a8d2586194785fd5497f82e709`; the matching gcno and gcda SHA-256 values
are `8687794165d3c83883cf62c1f8ae7fda80b2c86576f1b2f4898038412f7e95df` and
`a16070f0a1f92174686d5bcfbc1842deaef671f54568e4a17ee8108f3a80588d`. Production remains exactly binding
`956ca60d3be5c67535d65d482494a448f541822fa738411ba1f14c0f59fddfa2` with changed body
`4f25091ee28206a8ba983be973e814bc2adf1715c436d57a090d28c7fa33f372`. Existing aggregate evidence remains retained;
one accidentally started redundant aggregate run was stopped and supplies no claim.

The next frozen performance admission first produced a sandbox-only zero-sample failure at
`/tmp/phase12-no-adapter-run-20261204-10/failed.json` because the restricted process could not reach the user systemd
bus. The approved host run at `/tmp/phase12-no-adapter-run-20261204-11/failed.json` then completed `b1-p1-before` with
the required output digest and fixed workload, but its next host guard found unrelated executable
`/tmp/q4w/r4/tests-q6p4` (PID 21303). It stopped after 1/28 samples in 13.62 seconds. Neither failed admission supplies a
ratio or performance claim, and the campaign is not repeatedly restarted while the external benchmark remains active.

The same focused inspection case now includes `/task diff` at every lifecycle standing and proves that it leaves native
records, source bytes and invocation count unchanged. The exact case still passes **1/1**, with zero failed assertions
or unexpected errors. Its body SHA-256 is now
`37f24805a3bef9b60153dbc6a797f297e924f61f14e2ccdd6f123ed80452befb`. Against the immediately preceding focused
counter, this one command executes 193 additional lines in `model_runner-cli-tasks.adb`; 96 of those lines were
uncovered in the last consolidated `45e2...` differential universe. The focused gcov JSON is
`/tmp/phase12-context-handler-coverage/task-diff-extract/model_runner-cli-tasks.gcov.json.gz`, SHA-256
`7f094f10d1beecad2d0d608d96c60ba3f47ae282c54865dae4762b93223d6550`; matching gcno/gcda SHA-256 values are
`8687794165d3c83883cf62c1f8ae7fda80b2c86576f1b2f4898038412f7e95df` and
`2ea2b57034a96eefff13ac40bd431b8d383561f0449eaafa28305de867e7cba6`. This is a source-scoped gain, not a refreshed
aggregate percentage; the full exact-current merge remains deferred until the focused campaign is complete.

The inspection expansion exposed two stale effective-view lookups in the same production body: completed analysis
results were sought as `runtime.last_result`, although that native fact remains in task state, and blocked readiness was
sought as `runtime.blocked_by`, although the effective view exposes top-level `blocked_by`. Both repairs remain within
`model_runner-cli-tasks.adb`; the production delta is still exactly one file. A completed no-change analysis now shows
its retained summary and multiline findings without changing native records or source. The current body SHA-256 is
`56d5b596e3687b317071a9ac9012700bac9be78d5d085b475a1cb10742e335bf`; all 586 owner production files match
`/tmp/phase12-current-binding-analysis-display.json`, SHA-256
`f5f49bb6010fb1fc150501ba73f4141aec251bf7f4204abf877f3cf4e781b0aa`.

Only groups that exercise the changed handler were relinked against its instrumented object. The owner CLI group passes
**143/143** and the owner workflow group passes **27/27**, each with zero failed assertions or unexpected errors; the
strengthened current inspection case also passes 1/1. Current test-body SHA-256 values are
`ec4026293584d15342080b6689bc3518b4f98e641ee6804cb6f5c561c4516d64` and
`39cd8b8cd4ef17c53896c64e8221e071e34d52c38ce2792ba6826465d5a451d2`. The merged exact-current handler receipt is
`/tmp/phase12-cli-workflow-current-merged/extract/model_runner-cli-tasks.gcov.json.gz`, SHA-256
`53f37fd2bee82bb1a969a6006ec5b603966c32eb2c5df722042897a983856a6f`; matching gcno/gcda SHA-256 values are
`ccd6da9ce882f1ef3f14638f2b0867405b3981a18440e7ab1a787b4eb7d4c48b` and
`0391f08b89c3a41e37b45e90242dcc63a4ed4e56b970ff89720175eacd773b0a`. It covers 3,538/4,851 emitted handler lines
(72.93%). Replacing only the prior body in the last consolidated universe gives 136,983/163,703 (83.6778%); this is a
source-scoped estimate, not the final aggregate receipt, and remains 10,350 covered lines short of the 90% gate.

The performance workspace is refreshed without rebuilding either probe because the changed CLI task handler is not
linked into them. `/tmp/phase12-no-adapter-analysis-display` hard-links every unchanged frozen artifact and independently
replaces only the current source copy, 586-source manifest and launcher. Both its source copy and the owner match all 586
manifest records. The candidate binary remains
`698d36c520700f6b7f33a5bc021d90c088332875d396b8bde042836d5145ec1d`, the 19-archive dependency manifest remains
`668925813362bae9339df79a670508eaf7e450f99e4ca22119726ab626c171a8`, and the new launcher SHA-256 is
`c8895348d6bb6f8dd810a5045731a6d6b758d0260222940858598a80b268cfb8`. Perl syntax validation passes. The unchanged
28-sample/two-batch/1.05 protocol is ready for one quiet admitted execution; no result is claimed yet.

The first current-manifest admission retained at `/tmp/phase12-no-adapter-run-20261204-12/failed.json` stopped before
sample 1 in 0.029 seconds: its first host guard found unrelated executable `/tmp/q4w/r4/tests-q8p` (PID 60517), which
started after the preceding quiet-host observation. The zero-sample receipt supplies no performance claim and is not
restarted while that external benchmark remains active.

A separate per-case CPU diagnostic uses the unchanged owner production objects at binding `956ca6...` and exactly
the normal `Ready_For_The_Suite` setup. AUnit visits the filter twice per case; summing its successive CPU deltas
retains both visits and gives one CPU total per case. It uses the unchanged gate's `Host_Load.Processor_Seconds`
reader (this process and Ada tasks, excluding subprocess CPU). All 67 native Inkling cases pass. Their combined
parent/task cost is 119.07 CPU-seconds under concurrent host activity. Three cases account for 103.51 seconds:
earlier prefix fallback / sixteen-query Q4T tiling 36.27; checkpoint restoration past a slid window 35.98; timed
DSpark policy 31.26. The remaining 64 use 15.56 CPU-seconds. This is diagnostic evidence, not a quiet qualification,
matched performance result or approved optimization. Its summary is
`/tmp/phase12-cpu-case-profile/inkling-cpu-summary.json`, SHA-256
`cc716a00de32505f8068835f905dcfe47e3af820d36608c99cda7f92acc0765a`.
The older private Sequential_Dot experiment remains unapplied. Its older baseline and candidate trees now differ in
five production bodies, so their preexisting binaries are not a clean one-change A/B for the current source. A fresh
stack sample of the costly prefix case is being taken before choosing any production change. Workloads, gates,
thread counts and numerical oracles are not shortened or relaxed.

CPU hotspot sampling of the costly prefix case passes its unchanged numerical oracle with 6,622 recorded samples
and zero lost samples. Self samples concentrate in the quantized reference tile (30.68%), attention accumulation
(8.88%), convolution (8.16%) and worker dispatch/waiting. Reports and raw data are retained under
`/tmp/phase12-cpu-case-profile/earlier-prefix-perf*`; restricted kernel symbols remain unresolved. These are diagnostic
samples, without a quiet timing or performance qualification claim.

A private compiler-isolation trial keeps the existing fold arithmetic and checks but adds `No_Inline (Fold)`.
All four interleaved diagnostic executions pass the same prefix oracle. Baseline CPU totals are 24.18 and 23.09
seconds; candidate totals are 47.16 and 25.17, with documented concurrent-host variation. No reliable benefit is
established, so the trial remains unapplied. Its retained result is
`/tmp/phase12-fold-isolation-trial/diagnostic-result.json`. The next isolated trial hoists repeated output-vector
index calculation out of the row loop; arithmetic operations, range checks and validity checks are retained.
The owner production source remains binding `956ca6...`; neither trial supplies release evidence.

The shared task-display repair is now strictly built and source-bound: all 586 production sources match manifest
`f5f49bb6010fb1fc150501ba73f4141aec251bf7f4204abf877f3cf4e781b0aa`; the changed task body is
`56d5b596e3687b317071a9ac9012700bac9be78d5d085b475a1cb10742e335bf`. The normal owner validation build passes in
75.33 seconds, log SHA-256 `5e08bbadc251a73dbf74b175b957780f55361b3d0a82065701f1db5db587e8d1`.
All 27 native workflow cases then pass with zero failed assertions or unexpected errors, log SHA-256
`3d601b3d5c05800d1b0a46612b857e387f316484f2803a2e07fc290c6ba53c10`.
The frozen source, native runner and harness are retained under `/tmp/phase12-native-latest.k49pyK`; their executable
SHA-256 values are `4ef54ff1a42adec551965af9ab13ea4b6eaf116e4480fc21574113b6f7ab2d29` and
`c586ce5aba7a6f46e0b8bf44824452d9dcfb44482869e9d0cdd7d64a4cb8cb1d`. The final source recheck matches the snapshot.
Earlier `956ca6...` focused receipts and `45e2...` aggregate results retain their original identities.

The inference probes and 19 dependency archives remain unchanged because these CLI display changes are outside the
probe's linked closure. A new performance launcher changes only the full source manifest, its digest and frozen source
root to the validated `f5f49...` snapshot; the workload, binary identities, 28 samples, both batches, resource bounds,
output digest and 1.05 ratio gates remain unchanged. Immediate admission again refused concurrent Qwen/compiler jobs
without starting a sample. A bounded passive monitor now waits for ten quiet five-second snapshots under the exclusive
host lock, releases admission when competing work appears, and launches one campaign only. A campaign failure ends the
monitor without retrying samples. It observes for at most 1,800 seconds; no quiet or performance pass is claimed yet.

A source-scoped workflow addition exercises `/work` option, profile, step-count and model preflight refusals, followed
by real child-process failure and success after the GGUF magic check. It proves that invalid inputs leave accepted
authority unchanged, a started agent which cannot complete retains one blocked attempt, and a successful answer still
passes independent verification before completion without rewriting implementation. The focused current runner passes
the single case with zero failures or errors; its binary SHA-256 is
`92cfdafc5c9ff8d25fd22fb6b659c4815f6808833f3c77c7e36b9397c60afec0`. Test-main and case-source SHA-256 values are
`67cfe20e6565d253619c26e677447357af56e3c56f6ac26583c4b0a73722bbdd` and
`08dcb0585f824080f9364cb4268a529f338f58ba06178ccd3d29341a0eb2093d`. Exact current `CLI.Work` counters from the
parent and two child processes cover 607/1,530 executable lines in this focused case, including 136 lines that were
uncovered in the last aggregate. The gcov JSON, note and merged counter SHA-256 values are respectively
`ef3112d57b7f96469fcff4ae636e5c5e9fcd84f71b039968980ba5a9a3a2d752`,
`ad9237e7e6c4173f2f241656af29fc98bdc712398f013579fdbebdcc97d1176c` and
`bbbfc1555805da9dec1538dbe33a7dee1753f75049b94e9ed50ab5bb7f30de52`. Replacing the exact task handler and adding
these newly reached byte-identical work-command lines gives a provisional 137,119/163,703 (83.7608%), leaving 10,214
lines to 90%. This is differential evidence, not the final aggregate receipt.

The same retained harness then instruments only six additional byte-identical units: project-command routing, intents,
choosers, work lifecycle, verification and process execution. Source hashes match the owner before compilation. The
single refusal/lifecycle case and the single inspection/evidence case both pass with zero failures or errors; no other
suite case runs. Their merged parent/child counters newly reach 55 command-routing lines, 17 work-audit/execution lines
and one additional `CLI.Work` line beyond all prior receipts. The relinked focused binary SHA-256 is
`70b63e377b93ca57e16b266a4e665de3c6aae95b396f318b8997db010412f038`. Project-command, `CLI.Work` and framework-work
gcov JSON SHA-256 values are `41215b3e2b92b40e8016b8d5fb91319be12d5db6a30bbc1d91c28d1cc1b7e784`,
`c38e8ac3566c86d4b4e1f860d2d003baf87e02338c678244fee87742068eb5a8` and
`fdcab0f63e34003cfad8abb9cd91510e400c685b1b2ae7d3f1a48831e2b831aa`. The corresponding merged counter SHA-256
values are `07a2bc5cd0cfc8649ce7cb745b4d968296477da85f7e2c2d9e6f683bccd71102`,
`81121e3948c646734faef155668e57d42a41de73ec7aac0a659ff26703740593` and
`7d0d2b5cbdf4608f68d1dd623102add12e450e8b49bdebb0e0fa759e3fd1d151`. The provisional source-scoped aggregate is
therefore 137,192/163,703 (83.8054%), leaving 10,141 lines to 90%; final reconciliation remains deferred until the
focused campaign is complete.

The complete 27-case workflow group is then replayed once against those instrumented units. A relocated harness first
passes 26 cases; the native-headless case cannot start its expected `../bin/model_runner` and returns empty output.
Placing the already qualified runner SHA-256 `4ef54ff1a42adec551965af9ab13ea4b6eaf116e4480fc21574113b6f7ab2d29`
and its catalog at that unchanged relative fixture path makes the remaining case pass 1/1. This is a harness-layout
failure, not a production or test failure; no group rerun follows. Merging the 26-case run and exact remaining case
reaches no additional aggregate lines beyond the two focused cases above, so the 83.8054% estimate is unchanged. The
broader project-command, `CLI.Work` and framework-work gcov JSON SHA-256 values are
`671b59941f816d161e18b34f2a7ca257111b5d263389f6fb6a93c682b5dd5d31`,
`fbb1af1ebe0a0b5e80afe39da095904397da0484c57fc9092653130629968725` and
`171483e5ef19d7feba3c920ce6c7be29bb6ab9d2ad00a998575b69a56c3073c9`; their merged counter SHA-256 values are
`f00cb74c08b7dd60a97dc70e14ed6f1f3ddb587b58a2106dd3f24797a79a196f`,
`1acf29924ee8661d00ba4bcfdb11a6fc3f49cdc739b0eea15123b90dbb8a7bd0` and
`07d36e8e4c27b49d465c471249d0c6df3342556341e71ae546dcb1bcf5b97b12`.

The genuine 8B native-work proof is refreshed for frozen source `f5f49...` and runner
`4ef54ff1a42adec551965af9ab13ea4b6eaf116e4480fc21574113b6f7ab2d29`. In a new private project, Qwen3-8B-Q4_K_M
produces 71 tokens in 130 recorded seconds and makes one actual `edit_file` call, changing only the explicitly
permitted subtraction expression to addition. The protected oracle first fails after strict compilation; following
model work it is independently rebuilt from scratch and passes 1,089 addition pairs, both boundary identities and
both overflow rejections. Native `VER-000001` passes, remains current, and all four completion gates pass.

All nine protected inputs, including the oracle, interface, toolchain lock, runner, source manifest and actual model
bytes, retain their exact hashes. Exact request replay returns a byte-identical outcome with one invocation total;
the public invocation and verification records remain byte-identical. Changing the timeout under that operation ID
is refused as `MR-FRAMEWORK-0012` with native exit 6. Alire maps this nonzero child status to its own exit 1; both the
wrapped observation and direct native confirmation are retained. The complete proof report is
`/tmp/phase12-native-model-proof-current.fameja76/report.json`, SHA-256
`ab362735f63b13033a6a0881de5544aa7eed3a97a9cb76959c4ac0091e7e9d5e`. It remains an explicit bounded passage-edit
proof, not a general coding-quality claim or aggregate release receipt. All earlier proof attempts remain retained.

The single passive performance admission did find 45 sustained quiet seconds, then its unchanged campaign completed
12/28 samples before an unrelated compiler invalidated the window. The failed receipt is retained at
`/tmp/phase12-passive-task-show-perf.bWJOjM/campaign/failed.json`; elapsed time was 72.147 seconds. Its process ancestry
places the competing compiler under another session, while this session's shared-lock work waited. No partial ratio,
performance pass or sample retry is claimed. The monitor has exited and is no longer reserving the host.

A single focused result-triage case now covers ambiguous result selection, mixed issue/analysis dismissal, empty
all-operation sets, ambiguous and non-issue restoration, multi-restore, rejected reason syntax and duplicate IDs. An
initial test expectation incorrectly required a diagnostic code for the correctly refused analysis restoration; the
fixture was narrowed to the command's stable `not an issue` result and the same case then passes 1/1 with zero failed
assertions or unexpected errors. No workflow group or aggregate suite was rerun. The test binary and case-source
SHA-256 values are `bca21eadad4f18536671af15c6d03435ea9d83eb115e4dd954dce2fb0c8effad` and
`89f53d71f90e5e1626ecbba3be467d89de37650d4ca55fc74f119cf1ebf3bee2`. Its exact-current project-command gcov JSON,
note and counter SHA-256 values are `3f1b50e2387b3aaabd381338234d633b9a007059f441f1044b9eab1384c6adcf`,
`093f191311912da0924bfaee0f4fe3ba59c965525e6cbe425a0beba8ee9ae99f` and
`f1b09f07ca51885ff2c08736a4cf5289d04703f0ceb70183035b62c197ea326e`. Relative to both the last consolidated
receipt and the already counted 27-case workflow evidence, it reaches 65 new lines in result display and triage. The
provisional source-scoped aggregate is therefore 137,257/163,703 (83.8451%), leaving 10,076 lines to 90%; exact final
reconciliation remains deferred until the focused campaign is complete.

A separate adapter-only coverage run preserves frozen source f5f49 and instruments only CLI.Work and
CLI.Headless_Work; inference remains at its original native optimization. The genuine 8B passage edit succeeds
with one invocation and edit, 71 generated tokens and 121 recorded seconds. Forced independent arithmetic
verification, all four current native gates, nine protected inputs, exact replay and conflict refusal pass.
Every executable, object and coverage-note identity remains unchanged across execution.

The complete emitted-line inventories are retained: CLI.Work covers 195/1,548 lines and CLI.Headless_Work
333/571. Compared with the retained source-identical 45e union, this contributes 23 and four new lines.
The partial receipt /tmp/phase12-work-adapter-coverage/adapter-evidence/summary.json has SHA-256
9e303a7aa1360a9ae2040e5522d8b6678cb9320889ae5be6a9122992ba73a8a9; validation summary SHA-256 is
2ec9f2c3daa93f087067d3447aaa2e8c450649ecd8caf33ecf81fda2c9abfd61. No aggregate percentage or 90% pass is inferred.

An additional private workflow oracle passes for explicitly refused agent proposals, both verified workspace
work and blocked work. It preserves configuration permissions, existing candidate approval, task counts,
project source and exactly one agent call. Operator guidance names distinct proposed tasks and avoids offering
an existing candidate again. The first fixture used inherited default grants, which legitimately allowed
candidate proposals; the passing version explicitly sets propose_tasks and create_children to off at both
project and kind levels. Production permission defaults are unchanged. The successful log SHA-256 is
522dd4e57ba01ea6b035074c5947269fdeb7795ee4b9fb8eb903854e6f4906af. Owner integration and coverage remain pending.

The additional proposal-refusal oracle is integrated as the 28th owner workflow case. The unchanged strict
validation build passes in 103.84 seconds, log SHA-256
41c852418a474089a0033a037991a9a7e3213776b4d8b4a3448f794acbe10d42.
All 28 workflow cases pass, with zero failed assertions or unexpected errors; log SHA-256
3be2a0e68189917457ad6d05896873538729c38d25f290c8f0beffe1d10211a3.
The new child has SHA-256 914308da857cd31454a1e0e319499986d2fe44097183a0a8835d2f02739d385a.
Existing concurrent test expansions are preserved. All 586 production source hashes still match f5f49;
production behavior and permission defaults are unchanged.

The additive partial coverage receipt is
/tmp/phase12-work-adapter-coverage/adapter-plus-proposal-evidence/summary.json, SHA-256
5ef0970339728c8b51902cd47878c6af9042c94d4404e0aaac1cdd9642967613.
It retains all 1,548 emitted CLI.Work lines and covers 555; CLI.Headless_Work remains 333/571.
Compared with the retained source-identical 45e union, combined new coverage is 130 CLI.Work lines and four
headless lines, including the earlier real-model contribution. This is 107 additional lines from the proposal
oracle; it is not an aggregate coverage pass. The original source-bound receipts remain unchanged.

The DSpark timing-policy fixture now generates 320 rather than 384 tokens. The policy's source-defined 256-token
winning hold still completes and its later slowdown is still rechecked; attempted 128- and 192-token bounds correctly
failed that assertion and were not retained. The final single case passes 1/1 with zero failed assertions or errors.
Its test-source and native test-binary SHA-256 values are
`2a09cb6fb83a6f0e0fb2ca4ba9e6fbd21819ec03a1fc9e7ea23c4ad6d5689603` and
`6b518409916000a77a82f57534de52d137a791a22390e1a09d4d13071913760c`. Its 41.55 processor seconds were observed
while the external eight-thread Qwen campaign remained active, so they are retained only as a passing control and not
as quiet timing qualification. No production source changed for this reduction.

The existing evidence-display case is strengthened with schema-valid, serialized invocation, verification and agent
records. It covers all four retained tool-call encodings, requirement-scoped and project-scoped checks, and an
explicitly empty agent summary; every record is byte-identical after display. The single exact-current instrumented
case passes 1/1 with zero failed assertions or errors; no framework group or aggregate suite runs. Its test source and
harness SHA-256 values are `f8c0ec23785d503364827a4b6bc7c3a1d9c0b489e1870aee1ab1e675969a5426` and
`7907778cd8b368d5ebe073da398388274ea39e448e8408c6c7cbbb82f4583383`. The project-command and framework-work gcov
JSON SHA-256 values are `d0a37b08294c5a9e70b7f1c0a2d1c91aa119bc9bc609d614f1925b0007d3b4ff` and
`d1547d46cbee2c5dbe79f3edf41d9b4ba72bb3896c578b420d2a66c7a6cf544e`; their counters are
`69db15183e9bc2dc7dd219c4525a6f82c520f7240218f8076aea3f4cb33ab03e` and
`cc1e0491662a3e1aefa8b90d4eb61ce229f5b485aa100a123007366fca56f466`. Relative to the consolidated receipt, the
27-case workflow evidence and result-triage evidence, it reaches 34 new result-display lines and one work-audit line.

The separately produced adapter-plus-proposal receipt is then reconciled against the same prior line sets rather than
added arithmetically: 107 of its covered `CLI.Work` lines and four `CLI.Headless_Work` lines are not present in the
earlier exact-current receipts. Together, the two non-overlapping additions contribute 146 lines. The provisional
source-scoped aggregate is therefore 137,403/163,703 (83.9343%), leaving 9,930 lines to 90%; exact final reconciliation
remains deferred until the focused campaign is complete.

A focused task-lifecycle refusal case now also covers read-only task help, empty and non-empty bulk verification,
empty and post-verification bulk integration, candidate cancel/reopen refusals, accepted-state move refusal, and
idempotent cancellation. The exact-current case passes 1/1 with zero failures or errors; no group or aggregate suite
was rerun. Its test-source, scratch-binary, gcov JSON, note and counter SHA-256 values are respectively
`d8a4049ce684ff06fcb33b57f423f5577b096c8cacfa1087857a9fc1e5e76600`,
`57c6cf72c345395ad73a232e4d46a46a34463289ae4d597b8caf4a877e93e04d`,
`b2b1a8db1bf15802d5878f9babd1936b7caafd292faa63a5549ef96d0f744462`,
`ccd6da9ce882f1ef3f14638f2b0867405b3981a18440e7ab1a787b4eb7d4c48b` and
`6ecd26f33f4e142b76d84955d7ff08a423fa00ec088e55e4e03c66e78d6b06e6`. The receipt adds 43 non-overlapping
`CLI.Tasks` lines, taking the provisional source-scoped aggregate to 137,446/163,703 (83.9606%) and leaving 9,887
lines to 90%. Exact final reconciliation remains deferred until the focused campaign is complete.

Focused dependency and retained-copy expansions then cover missing-state, terminal-dependency, unfinished-part,
numeric-copy, explicit-list and multi-copy ambiguity/drop paths. They expose and lock down a permission defect:
granting back one of two withheld capabilities passed an exact replacement to `Edit`, but `Edit` treated it as raw
user input and re-merged the removed restriction. The one-line `Inputs` guard now limits that merge to direct edit
input. The expanded task-refusal and permission-bound cases each pass 1/1 with zero failures or errors; no group or
aggregate suite was rerun. Their test-source SHA-256 values are
`02c6199f9596493b6d433e41e7edeaedfd75641ca3430b69eacb5e27ac4dc9c6` and
`ba84483818d865f72898f09b64cb44aa2ec133cfeb94d71d143280c34e55f570`; the exact-current gcov JSON values are
`3e9b0d80b0bcd99f91bcc4cb82a25d7e49a59258b55d21383c1df631379be967` and
`20691c022aeec45042325221fa040bc0e345bbd9839b9b1533d6f228d58d6e82`. The current `CLI.Tasks` source, gcno,
focused binary and union receipt SHA-256 values are respectively
`d58b660e5f3d98e8695a116de1f429ff7b8e8f0245f9e0faadf48a01d6d5116c`,
`02f11723647a087ab9833f5bba3ebb045c17e32e3a74b8c97b3673f5ed587549`,
`af5e5ddf27ac67face050f6209a1fa19bc49ee1dae889873a6968c75b6abf659` and
`f438333accdbaa9d83fdcc89782372b02ba0f732dbe37d4904aac0135166fff8`. The exact-current optimized handler universe
is now 4,757 lines rather than 4,851, with 3,708 covered (77.9483%); the changed permission condition itself is
exact-current covered. Replacing the superseded handler universe makes the provisional source-scoped aggregate
137,480/163,609 (84.0296%), leaving 9,769 lines to 90%. The refreshed 586-record production binding has zero
mismatches and SHA-256 `9bfdc9d6bd370c249eb6e6e5909c4e2e2cbc811285a5d6286d22982876582150`.

Three focused integration cases then cover missing-target guidance while work waits, a conflict-free `anyway`, a
redundant discard, and `resolved anyway` preserving the displaced project edit in a named `replaced-*` copy. Each
case passes 1/1 with zero failures or errors; no group or aggregate suite was rerun. Their exact-current `CLI.Tasks`
gcov JSON SHA-256 values are `561b62da32956825864f48db1893a48a1088969899abaa208cbf1ca8e92771f7`,
`f79f6003eec44ad7af6b7bb134b021ae2650494b2364acf71a298898fb58157a` and
`017490a8b5f1dd28c300e27333a4a2713cda4c42d45f28db993f21357f2606d8`. They add 47 non-overlapping handler
lines. The refreshed handler union is 3,755/4,757 (78.9363%), receipt SHA-256
`1f2127c55b461daafa0776b544f43b3f1c7977dc32012d4c251d87f294524f63`; the provisional source-scoped aggregate is
therefore 137,527/163,609 (84.0583%), leaving 9,722 lines to 90%.

A single focused extension covers the ambiguous two-task integration prompt: both waiting tasks and the explicit
`/task integrate all` route are reported, while neither task nor the project is changed. The exact case passes 1/1
with zero failures or errors; no group or aggregate suite was rerun. The test-source, focused binary and exact-current
gcov JSON SHA-256 values are respectively `c13ebb2d8abac6442238be246c99a5348c58d6c2f93a64d67b0c142341248705`,
`76fba473bc4289da63a06af3240bed5383d9052e54da76ff4e23a5a671a92bdc` and
`8fd75314b83fe4386e592091ad3a580033b046476db45a7f5bccfc5f5dceaa1f`. It adds one non-overlapping handler line.
The refreshed handler union is 3,756/4,757 (78.9573%), receipt SHA-256
`2652e4fd2aa030ebaf360ae61bd3c828194486017148499207491efca082c1f7`; the provisional source-scoped aggregate is
therefore 137,528/163,609 (84.0589%), leaving 9,721 lines to 90%.

One isolated derivation case covers creation from an accepted requirement through the typed task handler, repeated
idempotent derivation through the top-level command, guidance back to an explicitly rejected derived task, and the
unchanged standing after explicit reconsideration. It passes 1/1 with zero failures or errors; no group or aggregate
suite was rerun. The parent test source, separate case source, focused binary and exact-current gcov JSON SHA-256
values are respectively
`1b4fbbfaa62dd4fddae3a3b2737d7bca1c5263fef24d82d792b4c717d20a6586`,
`183f25f545f33dd7aa57b4fd04224dcbb6b96cf651392141b67d62e191a0d434`,
`50b7cc34fd035125cc64eb9c53be057e367c8c12bba0149c0fd18724ef900062` and
`15ecc7550a0247d4a6ab5aa5b375bff04a6eda30e397ece5717934add5232db9`. It adds 28 non-overlapping handler lines.
The refreshed handler union is 3,784/4,757 (79.5459%), receipt SHA-256
`a8a4263052d7e4f771e0ef58cf7a292a6bd7d209485d1a2469acdd5ffb500d55`; the provisional source-scoped aggregate is
therefore 137,556/163,609 (84.0761%), leaving 9,693 lines to 90%.

The focused permission-bound case now also proves that the effective task view reports an accepted governing
decision, its accepted requirement and an applicable project specification without changing either task or
configuration authority. It passes 1/1 with zero failures or errors; no group or aggregate suite was rerun. The
test-source, focused-binary and exact-current gcov JSON SHA-256 values are respectively
`988b4fd08e3137b097f02890f4f4c1c1650aea26be0d5256f41e02a3665d7cbb`,
`a31526d1b95b338f4c46c68c088fa8c641a6ebb5f6aff3afbf346752a3f60c91` and
`fc2d2dc6f4c3e5f3c170b9918357c1a2880698bec8f6693cda7f33cbc4c3dbd4`. It adds 47 non-overlapping handler lines.
The refreshed handler union is 3,831/4,757 (80.5340%), receipt SHA-256
`65d9af1d8ff8b4919f6e3e4cc19f774d92df55fcf1bcd0d4cadc6a49b9257648`; the provisional source-scoped aggregate is
therefore 137,603/163,609 (84.1048%), leaving 9,646 lines to 90%.

A receipt-only reconciliation then unions every retained passing focused counter for unchanged instrumented units,
verifies each current source hash against the consolidated baseline record, and replaces the changed task handler with
its separately mapped exact-current universe. It runs no tests. The eight unchanged units add 335 non-overlapping lines:
137 in `CLI.Work`, 99 in result display, 41 in state display, 26 in work integration, 14 in work audit, ten in the
project-command parent, and four each in command routing and work execution. The combined receipt is
`/tmp/phase12-focused-current-union.json`, SHA-256
`a6431da62ea32cc31df8f77af658181a90e36e8349e43a6a888a4d6d37f72f63`. It supersedes the hand-added estimate with
137,611/163,609 (84.1097%), leaving 9,638 lines to 90%.

The exact-current frozen no-adapter campaign then completes in a genuinely quiet admitted window. Its historical and
candidate probes remain SHA-256 `eeacd964eb8e0a7c01d32f930609450b25cae9dd3dd1f49068e4abe8bce4fc08` and
`698d36c520700f6b7f33a5bc021d90c088332875d396b8bde042836d5145ec1d`; the candidate still excludes the changed CLI
task handler from its link closure, while the 586-source snapshot and owner both match binding `9bfdc9...`. All 28
fixed-workload samples pass their digest, mode, RSS and host-guard checks. Both independent batches pass the unchanged
1.05 limits: prompt/decode paired median ratios are 0.226511449/0.439164165 and
0.227407223/0.431560615. The run finishes in 171.412 seconds. Input manifests are byte-identical before and after,
SHA-256 `ddc01c61de539b65b89a9b22af65d5d9b700553be2db37b6f02436c1cd501d2b`; the plan, launcher and final result
SHA-256 values are respectively `e1f9f7121ab9567c8ef49dbb8c8dcf1ee2f87278b7a93b0ac81edae883c6eadf`,
`e2967226093898e65c2b5bb5bc6641462812567f70d094d3e02d053115b46635` and
`0861e887122b7fa52cd56c984b800a2befba4de53e80fce70bc914c016a79ca7`. This resolved P12-B015 for binding
`9bfdc9...` without rebuilding or rerunning an aggregate test suite; the later numerical repairs reopen current
requalification without changing that historical result.

The checkpoint timing hotspot is narrowed to the contract it owns, not to an easier boundary: it still uses a
quantized model, 4,096-token context, prompts crossing the fixed 2,048 checkpoint interval and sliding window,
transformed-fourth cache, a replay bound below 256, and exact continuation logits against a fresh session. The
separate query-tile case retains the 128-wide Q4 arithmetic oracle, so the checkpoint case returns to the fixture's
normal 32-wide head. Its exact case passes 1/1 in 6.19 wall seconds and 15.37 user-plus-system CPU-seconds, versus the
earlier 35.98-second profile. Test source and focused binary SHA-256 values are
`61495b17522988222a01c692620c36ab963f485c047f206a9522e1abe0e27da8` and
`1d30d4148b28dc258f17b484133a7ad81f872a7e40c76999f285a238032fa0f9`.

A quiet matched baseline/candidate pair then evaluates the retained query-view hoist on the exact earlier-prefix and
sixteen-query Q4T case. Both pass, but baseline consumes 21.54 CPU-seconds and candidate 21.62. The optimization is
therefore neutral and remains unapplied; the earlier apparent 26.08-versus-36.27 gain is correctly treated as host
noise rather than production evidence.

The other two exact-current hotspots also pass in the same quiet window: the complete five-mode DSpark policy case,
including its 256-token winning hold and later slowdown recheck, consumes 23.92 CPU-seconds; the earlier-prefix and
sixteen-query Q4T case consumes 21.61. Together with the 15.37-second checkpoint case, the three now total 60.90
CPU-seconds rather than the earlier contended 103.51 profile. The source- and binary-bound diagnostic receipt is
`/tmp/phase12-current-hotspot-timing.json`, SHA-256
`1afcac7160571b6337ee59a7976bbf96948860ef798373de97eb1b8998fc89c1`. This is targeted timing evidence only; the
unchanged 140-second aggregate gate remains open.

The intermittent MCP ordering stall is traced to the test harness rather than a second production delta. Its large
command/hooks case stopped all fake servers only on the normal path; any AUnit assertion caught by the surrounding
suite unwound past cleanup and left helper trees alive for later cases. The block now has idempotent unconditional
cleanup for open config output, MCP servers, settings and all three temporary config files. The exact case passes 1/1
with zero failures or errors in 29.56 wall seconds, and a post-case process inspection finds no matching helper.
Test-source and focused-binary SHA-256 values are
`28ddb97cca473c32594bcc2b59bbb29c45ef25478ae59812e9ae9b041ebec8e5` and
`8c016ce499aac6c8c765326245829e59d7da751b46d8967ac0a54840da2f6f9a`. The final aggregate gate will confirm suite
ordering once; no redundant complete-suite run is started here.

Three further exact cases exercise only previously uncovered command and task lifecycle behavior. The bounded CLI
agent case passes 1/1 after adding real delegation, end-of-input `ask_user`, configured-command success, missing-command
and nonzero-command outcomes, plus confirmation refusal; its test source and command-runner gcov JSON SHA-256 values are
`107752d0afc28ebd41d69a85f1e81057685288d4d5ed212768d74dd526af2866` and
`b18314c7ceea7ff023dbe76fb6c801f26a0f4e1748a692fdff23049afc9532d8`. The manual-integration case passes 1/1 after
proving that ordinary accept, cancel, reopen and failure requests retain pending checked work, while explicit `anyway`
cancellation and failure keep a named `given-up-*` copy and do not install it. The task-authority case passes 1/1 after
refusing acceptance of a task whose only requirement is retired and bulk-accepting dependent tasks while naming the
one actually ready. Their gcov JSON SHA-256 values are respectively
`ab4d9e94da9952e48ecdd5d798d4d8a063c38567febd7259e58378784580553d` and
`4f2a3949099b1a0b74e6127bc3212dd227beef65bcd65ad5098265cf200672f5`.

The exact-current task-handler union is now 3,887/4,757 lines (81.7112%), receipt SHA-256
`190c686a0c48fd41cc4ca1098bb2be526aedc3d8eca7280d94a190add518c5cc`. Receipt-only reconciliation adds 159 lines in
the command-runner parent, two in its deepest run body and 56 in the changed task handler beyond the prior aggregate.
It runs no tests. The resulting source-scoped receipt is `/tmp/phase12-focused-current-union.json`, SHA-256
`4105ed6466c96aefddb0ee578a533c8f8456a4e75d0c6cefb130b2bb6800461e`: 137,828/163,609 (84.2423%), leaving 9,421
lines to 90%. The exact 586-source final reconciliation and unchanged aggregate acceptance run remain deferred until
the focused campaign is complete.

Delta-only validation of the sole current production change, `model_runner-cli-tasks.adb`, does not rerun a
repository group or aggregate suite. The exact permission-bound case and the exact task-inspection case each pass
**1/1**, with zero failed assertions or unexpected errors. Together they exercise every changed hunk: task-local
permission inheritance/withholding, effective blocked reasons, native analysis-result display, named and refused
context profiles, and unexpected context operands. The production source, two test sources and focused binary have
SHA-256 values `d58b660e5f3d98e8695a116de1f429ff7b8e8f0245f9e0faadf48a01d6d5116c`,
`7516ed883e520e924d5a72cb2408f8d6cf495fdae403897aeed1a8cf19c31702`,
`ec4026293584d15342080b6689bc3518b4f98e641ee6804cb6f5c561c4516d64` and
`41de778afd332081d51bffb971e4d963444c873bad2e1fe09e8e042122978bc7` respectively.

A receipt-only reconciliation then incorporates the retained passing focused counters without compiling or executing
another test. The changed task body is 3,946/4,757 lines (82.9514%); its receipt is
`/tmp/phase12-cli-tasks-current-union.json`, SHA-256
`27e4ec4b0ae24fe88950ab5246bdcd035847db61c7f6884f21c815f30032710e`. The source-scoped aggregate becomes
137,887/163,609 (84.2784%), leaving 9,362 lines to 90%; its receipt is
`/tmp/phase12-focused-current-union.json`, SHA-256
`9ea6885124fec0aec7007af79fbf25757bb21258d34534e1c631fee0b92603a0`. This is an evidence update only. The 90%
coverage gate and one final aggregate acceptance run remain open; no existing qualification evidence was discarded.

One additional exact case targets the previously uncovered image-command coordinator without running an image group
or aggregate suite. Deterministic tiny fixtures drive three complete 16x16, one-step commands through the text
encoder, denoiser, VAE and PNG writer: a plain uncached draw, a two-worker guided image-to-image draw producing two
numbered outputs, and a draw reusing the retained positive and negative prompt rows. The case restores the process's
prior CPU activation policy and passes **1/1** with zero failed assertions or unexpected errors in 1.2 seconds. The
production source, test source, focused binary and gcov JSON SHA-256 values are respectively
`5eaf66e6443b617bf881912ba99794708e1fc8328d22a2d9a2d3d87430d61497`,
`69f366f788b4179d9a62fc5ebd63535370b695da6b2fa0a1c51c5479dce3e997`,
`d8558810fc987729b4265ef1c27150987093b37002e4e15d888d392bda5220cf` and
`660ee1a0c4032d0dd8a849d38165de2ea79c1a53e022fe50edc577541dd59e68`. It executes 224/327 instrumented lines
(68.50%) and adds 180 non-overlapping lines over the retained baseline.

Receipt-only reconciliation now reports 138,067/163,609 executable production lines (84.3884%), leaving 9,182 to
90%. The refreshed aggregate receipt is `/tmp/phase12-focused-current-union.json`, SHA-256
`e04209d6373ef48de1fcd8a4045bf3c4cc5f87f08bb70785c99fc1d55600f3ef`. No production source changed, and no broad
test action was repeated.

The existing native workflow regression now also exercises the completion surface against the project state it
already creates. It checks all constrained configuration-value families, task fields and lifecycle actions,
requirement/decision links and governance, native descriptions, work, result, configuration, trace and path offers.
Only that exact case is replayed; it passes **1/1** with zero failed assertions or unexpected errors in 9.3 seconds.
The completion source, test source, focused binary and gcov JSON SHA-256 values are respectively
`b5c0dd9a93c2b4444b17bae108724696278c94388128486e7efa4af611081b35`,
`d04c651a5a5419f0fa612b358d260729e6bb6b766736c332b1106ee688248b35`,
`62de9e36fccf94a64eea0245a37a5081e76263d401f71108e4146cf8cee5a5ed` and
`eaaa20641051669d37baf78fda17e2389e50d42ccb41374207155be13728ee59`. It executes 622/832 instrumented completion
lines (74.76%) and contributes 213 non-overlapping lines over the retained baseline.

The receipt-only aggregate is now 138,280/163,609 executable production lines (84.5186%), leaving 8,969 to 90%.
The refreshed receipt is `/tmp/phase12-focused-current-union.json`, SHA-256
`b16a225f9d93ed75c061a8ab7226a8076ecae8b5238ec376ba3ed7d892fd1f36`. No production source, group test or aggregate
suite was changed or rerun.

The source-bound differential baseline is also refreshed from the later cumulative snapshot whose full inference,
CLI, workflow, vision and speech groups all passed against the same `45e2...` production binding. Its summary and raw
counter SHA-256 values are `f8c06c62c7bb52549317769364aa35071b9ab157510ea10ebf99af4156263418` and
`a92753bf29f88384a92d81df2798194f323b06641853f92ae7a098d488280acf`; the differential receipt is
`/tmp/phase12-targeted-current/current-source-differential-union.json`, SHA-256
`0df8611eeaf91f9ce1a3c29324025ddd78a83b2bf95f12023202626d1d9aa4e2`. Exact-current evidence rises to 98,692
lines while carried-only evidence falls to 38,178, but total union coverage is unchanged because every newly exact
line was already covered in the byte-identical prior campaign. This strengthens provenance without inflating the
percentage or rerunning a test.

Two acquisition cases and one projector-framing case add source-scoped evidence without a group or aggregate test
run. The Hub case loads a complete manifest-bound tiny model offline and refuses an unresolved reference through a
deliberately closed local proxy; the template case applies both a carried and file-backed chat template and refuses an
unreadable file. Each passes **1/1**. Their acquisition gcov JSON SHA-256 values are
`b0d6de4dad1c5a23b66dd931f4e3a8985870d13c3e7a592ba7fcb00456766af0` and
`057c799393eafe187ec89a6523031fde4138fbf66f143d78119312b11b997c8e`, contributing 44 and 17 non-overlapping lines.
The production acquisition source remains byte-identical at
`b61650d31ea7b4f4e64c8d795bb74c7b865a51b7ad0134e3c950452c4f9a40b4`.

The projector case opens local Qwen2.5-VL, MiniCPM-V 2, MiniCPM-V 3 and MiniCPM-V 4.6 fixtures, verifies their picture
and video framing, and refuses both a missing token family and a row-width mismatch. It passes **1/1**; its CLI.Pictures
gcov JSON SHA-256 is `c71bf2eec941301e9453081a36ffd11a509ae40502ba29c387040cc800fc9bce`, adding 67
non-overlapping lines. The CLI.Pictures production source remains byte-identical at
`8b2f439af3250149900a1ad5bdc3d14595b5bf77cd24e111fe9a92100412760e`. The CLI test source, vision parent, new
separate vision case and final focused binary SHA-256 values are respectively
`a4aae4fe09657ae4b59ee3b862d692656834bfd0ed8dfb820415a5a47e724364`,
`4b4e4e82948074bf01857fafb6b6a888747a459a72c6343a80315df874b34d2c`,
`a726d9b70c9a990b39c467a09b5568048e1a13b4172df1a7d676fcabf5b9ec81` and
`c895365332d5b3f5c32df42630064af1696c7423ef4269cda50e113061abde45`. Draft counters from an incompatible
`--raw` template invocation and two incorrect framing-count expectations remain failed and are excluded.

Receipt-only reconciliation now reports 138,408/163,609 executable production lines (84.5968%), leaving 8,841 to
90%. The refreshed aggregate receipt is `/tmp/phase12-focused-current-union.json`, SHA-256
`d4de0b873048abcc82fcb1a479beb14103e4c2f2e9eae58b487b00c9b16c6f0e`. No production source changed, and no broad
test action or final aggregate gate was repeated.

The register-local batch regression now also exercises atomic multi-identity validation, a valid multi-requirement
acceptance, implicit selection of the sole pending requirement, `reject all` and an idempotent empty `all` request.
Only that exact case is replayed; it passes **1/1** with zero failed assertions or unexpected errors. The production
intent source, test source, focused binary and gcov JSON SHA-256 values are respectively
`8e770621d4f21b8714d6be00be25b1a65232813ec94ef1f3c0a281ab13f06a10`,
`a9d36bdf4c7c78a3765d57220feed35e461f26bfcb26d9a929599a37f74aa991`,
`eec6207830f2818059728eb86e1cb90a8e11f6a2a7f1cc649617e9dff82c130b` and
`ec2447ef1ea881bf958ae9ef5e2c8f8eb093f0ae45ed48e16e228dc602374ab4`. It adds 46 non-overlapping lines in
`CLI.Intents` without changing production.

Receipt-only reconciliation now reports 138,454/163,609 executable production lines (84.6249%), leaving 8,795 to
90%. The refreshed aggregate receipt is `/tmp/phase12-focused-current-union.json`, SHA-256
`d708714c705a70615d20277d0ff09afb21524a1b0b386fc2414e001ece06b101`. No group or aggregate suite was rerun.

Three exact intent cases add the remaining source-scoped branch evidence in this batch. The document case explicitly
takes changed words from an imported requirement, proves the unchanged replay idempotent and refuses a missing source;
the governance case refuses absent rulings, ambiguous settings and invalid values, then preserves two accepted rulings
with explicit precedence; the revision case refuses incomplete creation, invalid scope, unsupported move fields and
backward lifecycle transitions while preserving accepted and retired standing. Each passes **1/1**, with zero failed
assertions or unexpected errors. Their gcov JSON SHA-256 values are respectively
`59d41b61fc7e455daa1e4c89ae91016394adfd53d0bf4a723660be00e6759386`,
`59d618d4e481e465281365237804224d734da7801dff8cf4e38b061199f0bc8f` and
`c416fb3e8d20f8ffdb3fc9b23e486ea2b01166bb16c0f448a38a788b59126191`; they add 66, 43 and 39 non-overlapping
`CLI.Intents` lines. Two incorrect retirement/field draft expectations remain failed and excluded.

The production intent source remains byte-identical at
`8e770621d4f21b8714d6be00be25b1a65232813ec94ef1f3c0a281ab13f06a10`. Receipt-only reconciliation now reports
138,602/163,609 executable production lines (84.7154%), leaving 8,647 to 90%. The refreshed aggregate receipt is
`/tmp/phase12-focused-current-union.json`, SHA-256
`ff1aca29d61cfee2fd9a820fc31cd391db9dd251d8de29d7346628afdcd03c13`. No production source, group test or aggregate
suite was changed or rerun.

The document-lifecycle case now also exercises the bootstrap parser's filename-numbered and table-status ADRs,
explicit `ADR-`, `DEC-` and `REQ-` sections, checklist criteria, labelled requirement and decision forms, a dated
decision, a process requirement, an adopted manual identity and a valid discovered fact. It distinguishes active
candidate records from an explicitly superseded ADR and retains the existing withdrawal, revival, rename and
accepted-source-loss checks. Only that exact case is replayed; it passes **1/1** with zero failed assertions or
unexpected errors. The production source, test source, focused binary and gcov JSON SHA-256 values are respectively
`de67635e79b79e4ac66e0ceb28d8b2bb3c559188f698d689d28f852938aaeb51`,
`e6adc6551fa9510d8d86a3003dec38af42e782db937c4c772d291dd7d3a0fc26`,
`a210260eaadf7d49f6a0b5239e2a8486e0b03e9d5cf0c3cbfc023d18f9eba767` and
`c22fb7b082d5d2c0afa64ee8a64eb77a2ae59b7d3d16153b83d1b2d06720a7f7`. It adds 138 non-overlapping
`Framework.Bootstrap` lines. Incorrect criteria-heading and preliminary entity-count draft receipts remain failed and
excluded.

Receipt-only reconciliation now reports 138,740/163,609 executable production lines (84.7997%), leaving 8,509 to
90%. The refreshed aggregate receipt is `/tmp/phase12-focused-current-union.json`, SHA-256
`117f1c68db7d38462b37147613469062f63c6b7b730be78484a665ffa8328071`. No production source, group test or aggregate
suite was changed or rerun.

The existing workflow-completion case now also checks standalone template discovery, the capability-specific setting
shapes, configured check profiles, current requirement text, task filter and kept-copy choices, project model paths and
the supported intent lifecycle choices. Only that exact case is replayed; it passes **1/1** with zero failed assertions
or unexpected errors. The production source, test source, focused binary and gcov JSON SHA-256 values are respectively
`b5c0dd9a93c2b4444b17bae108724696278c94388128486e7efa4af611081b35`,
`5a2ef1604aa26b42956a4866c35746379fc9962d726ee3fec03df3ef92fe1b3f`,
`2a564d27bd7bb04092fd1bcc8e322508dda966a7e9f85d24f6bfd3acb648b2d4` and
`6a2a6c31ce04d2b2d807a2b1574908c97a31581d30c36ba4520ab7775244bf8d`. It adds 80 non-overlapping
`CLI.Completion` lines without changing production. A sandbox-denied fixture cleanup and two incorrect move-target
expectations remain failed and excluded.

Receipt-only reconciliation now reports 138,820/163,609 executable production lines (84.8486%), leaving 8,429 to
90%. The refreshed aggregate receipt is `/tmp/phase12-focused-current-union.json`, SHA-256
`37d7495aac092530c5cd6300c2a1da8098f98056f8f83600dad0d825e201b4e8`. No production source, group test or aggregate
suite was changed or rerun.

The exact task-permission case now proves that an edit-level second withhold accumulates with the first while retaining
unrelated inherited source authority. It passes **1/1** with zero failed assertions or unexpected errors. The changed
production source, test source, focused binary and gcov JSON SHA-256 values are respectively
`d58b660e5f3d98e8695a116de1f429ff7b8e8f0245f9e0faadf48a01d6d5116c`,
`8c2923e59fb8374cf08e969c6cfd208f178e0c77ce6e1e988bf8c3631853c3d5`,
`1c00d76ce8d366c1b9cf7781655b241e680233e95b03ebaf5f9fd5033dec2613` and
`2a0652f63e9aacfad3eaa1f91e2b021c5386e29c754cb8f3ab5215e7dc1721e3`. It adds 15 non-overlapping lines in
`CLI.Tasks`. The changed-body union is now 3,961/4,757 lines (83.2668%), SHA-256
`1133f4251ab823bdd28e59b4b9c89f3d3fe12f47fc82b471c06075de94f74ba1`.

Receipt-only project reconciliation now reports 138,835/163,609 executable production lines (84.8578%), leaving 8,414
to 90%. The refreshed aggregate receipt is `/tmp/phase12-focused-current-union.json`, SHA-256
`937b15287f03e145aa6794783875843a237928960bea4ff6878d538f1652f205`. No production source, group test or aggregate
suite was changed or rerun.

Two exact task-handler regressions complete the next focused batch. The lifecycle case proves that a parent cannot
complete while a rejected child remains unresolved, then explicitly reconsiders and cancels that child and reports
both canceled parts when the parent completes through its real check gate. The permission case proves that editing a
task down to a capability forbidden by its project is refused atomically. Each passes **1/1** with zero failed
assertions or unexpected errors. Their test source, focused binary and gcov JSON SHA-256 values are respectively
`28b610d86eb78cb42908b34f73ac7f8aedb0795cc3748efe33f6aa750ff98d5b`,
`8762b07f247b5ff2ac1cc43d6245d8b5cb1d93c73a586a4e51057ce11c583b4b`,
`7d81bc1b80d46291df6c6fd61436f0781125cc1c868ca61b1d1c829c1a96ca9e` and
`d26234467e113911c5bf06b3c45bbee30f0cc0a029538f8b03ffab1a3927b3bf`,
`54f63c1312759ded66d7dbab5d638ff3d003e74ca777e7e0298335a9ccbbbfec`,
`4bb432fba91a2d89b4edcfb6484e2ced3cf14475d39ea04168b2c4cf5700c3d5`. They add 6 and 9 non-overlapping
`CLI.Tasks` lines. Two preliminary parent-completion expectations failed their real child/check gates and remain
excluded.

The changed-body union is now 3,976/4,757 lines (83.5821%), SHA-256
`fb1f895ef4ea33030fb65577ea0eeebcfd126c6a8e42d530578086165e502366`. Receipt-only project reconciliation now
reports 138,850/163,609 executable production lines (84.8670%), leaving 8,399 to 90%; its SHA-256 is
`e3155bad0bda9c0014620e330f6c831bd255e7c2c5aad3ef4a0f868151dca2ec`. No production source, group test or aggregate
suite was changed or rerun.

The document-lifecycle regression exposed contradictory bulk guidance in the changed handler: a task serving an
accepted requirement explicitly marked done was correctly directed to `/task complete`, then incorrectly included in
`/work all`. `CLI.Tasks` now excludes document-completed work from the bulk runnable set while preserving the explicit
completion instruction. The exact lifecycle case passes **1/1** with zero failed assertions or unexpected errors. The
production source, test source, focused binary and gcov JSON SHA-256 values are respectively
`2b3b8c0dce6a2e009f4d624c7453b8edbbbd5c49a77968d5f5fad360d383583e`,
`ccbce55a243e82c59b615e5a17f3dbf64b628c2580d546eb8f555dc17cbee746`,
`a77920833d3496b2369db3704249459780dd730c0f1c02667e88b007ee16fa71` and
`c5dd07326a6f6d1cc9f4362c12d5c1cac48854cdf541f269bb58cc124503573b`. Preliminary identity, structured-parser and
stale-snapshot runs remain failed and excluded.

The changed-body transition receipt proves that only line 6107 differs from the prior `d58b...` source, carries 3,975
covered byte-identical lines and takes that changed line only from the fresh receipt, where it executes four times. It
now covers 4,000/4,757 lines (84.0866%), SHA-256
`2967ab014f7be797fb748ffdd86f89bc7289ea9eb042df80f0fd6f3b1afdb204`. Receipt-only project reconciliation reports
138,874/163,609 executable production lines (84.8816%), leaving 8,375 to 90%; its SHA-256 is
`885594fad679bca0a23ad7c6360a838399aae262f2a1b6dc449122c00a4f6f1c`. No group test or aggregate suite was rerun.

Two further exact current-source cases cover task retitling and bounded creation. The derivation case proves that moving
a sole requirement updates both supported title forms, `Title (REQ-ID)` and `REQ-ID: Title`, without reviving ended
work. The creation case retains allowed source authority while reporting forbidden network authority as clipped and
also reports the duplicate active title. Each passes **1/1** with zero failed assertions or unexpected errors. Their
test source, focused binary and gcov JSON SHA-256 values are respectively
`697ca55c4da41c3d27c802139f2cbe5837d209e5ce9be93bd0aff611bc7d20e8`,
`7791ce713de581ad60de21359159e9061c701fac0a2d6af23562ceb6f31c35a9`,
`7e4c0dba37a5ab86be7d0e310f96855df3a43db7bd5d3b818421f807581c06f8` and
`2acee5c41ab94dee63a32edb7194187ea705144a659707a5d0dae6618bbef1c9`,
`5870bb121891771cfac697785e92fa67a04ad437058f15dc4b5f05f8ed98daae`,
`ef23445fe61bfe6efb5c3ddbf0952dd661f0041532dac1bf024da772ed5d795e`. They add 16 and 11 non-overlapping
`CLI.Tasks` lines. Three preliminary retitling identity/oracle drafts remain failed and excluded.

The changed-body union is now 4,027/4,757 lines (84.6542%), SHA-256
`2b14023b9e5e17a403b495486ce9adde6bd52b1c14c6e9b4847a70a81b20cfda`. Receipt-only project reconciliation reports
138,901/163,609 executable production lines (84.8981%), leaving 8,348 to 90%; its SHA-256 is
`c38d3153639650de938a0e4aea9ac6c658d8f1ad18ea9b5cda35869c82f555e1`. No production source, group test or aggregate
suite was changed or rerun in this batch.

Two further exact workflow cases pass after one parent-unit rebuild: retained work now exercises both empty and
nonempty `/task kept drop all`, and permission editing exercises refusal to remove a task's last capability plus an
idempotent attempt to withhold an absent explicit capability. The edited parent and separate body have SHA-256
`721345e1842df02dfc5ba7627b2e5ab2225d857dd9f056dc8a03dc01b2907fcf` and
`adb39e6a0f7f6cfa07164d853cdabc113b7c1612900bdc53d5fd130808272f63`; the linked isolated test binary is
`b1c6cb6dafbdaa3c30805363bdd01886337ce352d9d822dc6d9c11b940630a17`. Their exact receipts have SHA-256
`7d5e0f614af31ebfe6badadec2c942c4369ffd054df1ed77629db733acfff820` and
`20c2975db9d9abbc301c880ecf3a77f23aa961891d54a3d04af1f68b5ad930fa` and add 8 and 12 non-overlapping
`CLI.Tasks` lines. The changed-body union is 4,047/4,757 (85.0746%), SHA-256
`d7ca99788f89e833d0d93ae199f2a09c83024b08252f5b01cf785ca9566df4cb`. Receipt-only reconciliation is now
138,921/163,609 (84.9104%), leaving 8,328 lines to 90%, SHA-256
`1cffd3bad96e8316721d1fd2ec3c8390659218ce91968777f6ee1adca886b819`. No production source, group test or aggregate
suite was changed or rerun in this batch.

The exact refusal/lifecycle case now also distinguishes an invalid kind filter from a misspelled bare state and keeps
the task records byte-for-byte unchanged after each refusal. It passes 1/1 after the single parent-unit rebuild. Its
separate body, isolated binary and handler receipt have SHA-256
`f37e958864dcd315367478f88ee2edbfd8f8edf6a6bc20b16f275b7c46c1f5cb`,
`6a6ce0bcc130ceeca13c7247ba8080db612feea6d140b624472df8e4b199dbeb` and
`0d35b6bd6c8b8138bfc072e76284ea5ad5f8ea00a881014508ea0a69afdab074`. The receipt adds 15 non-overlapping
`CLI.Tasks` lines, taking that union to 4,062/4,757 (85.3900%), SHA-256
`d196c98f15b792f37fe60df61e211418071c68b89bbf508609a395d8912be378`.

A receipt audit also found two `CLI.Work` lines in the already-passing, ledger-bound refusal receipt that the newer
replacement receipt did not subsume. Its source-matched gcov JSON SHA-256 is
`421222d889e38de5f2313977241180968900228bbe25a07786b72c7ad8a579c0`; no test was replayed to recover it. The
receipt-only aggregate is now 138,938/163,609 (84.9208%), leaving 8,311 lines to 90%, SHA-256
`15f85b84864c387ed4c8858a8909121582757b6715821390a34550c15f238634`. No production source, group test or aggregate
suite was changed or rerun in this batch.

The exact CLI workflow case now also exercises candidate-intent completion, configured and profile governance values,
standing-instruction withdrawal by its persisted identifier, document and sibling-directory paths, an unknown move
identifier, and blocked-task plus unknown-specification descriptions. It passes 1/1 with zero failures or errors; two
preliminary assertion drafts are failed and excluded. The test source, isolated binary, completion receipt and
project-command receipt have SHA-256 `1822266223bf2a7b1285e5dcaf6515a5c87222377312d835e5020b56c0c7403e`,
`7a4e16adb69b724f45f467e7ade2d448e4d7e604d45390f5147ffbd4e6b5cc56`,
`832bfc8ccecf180f99c57115358804dbd98d01f06056bf54633c8955e13e4f83` and
`eaad69b7118fa1c22010870c3f6b81d4059b50307b950cd44ed30cd05a5e2248`. The accepted receipts add 16
`CLI.Completion`, six instruction-route and one config-display lines. Receipt-only reconciliation is now
138,961/163,609 (84.9348%), leaving 8,288 lines to 90%, SHA-256
`776a0fe5f0c4d38148a8f7803e03435e932f9b67a72b24c97e3ebd04217cc453`. No production source, group test or aggregate
suite was changed or rerun in this batch.

The exact framework input-resolution case now checks every public input kind's malformed-value contract, JSON
manifest project naming and relocation of a verification profile into the sole nested Alire crate. It passes 1/1 with
zero failed assertions or unexpected errors after instrumenting only `Framework.Configurations`. The unchanged
production source, test source, isolated binary and configuration receipt have SHA-256
`4aa81ed91bcf45a31b6a2ece69d854c5a3ee5ef87fc1e33842c457c588989587`,
`e6182b6507f9a384d1856e3202fe589f42d29844a15a28819d97f9e01e2d3bc9`,
`e4e94cdf4072ce5f4ca9c9ab1ff74beead4a3cfab0ec7fb867e98cf9c331859f` and
`947898ed717e6e5b863c78cfb9db727e7e13216f728e080e5592313ca6fb65a5`. The receipt adds 49 lines not present in the
current focused union. One invocation with an incorrect suite prefix ran zero tests and is excluded. The published
138,961/163,609 aggregate remains unchanged until the final receipt-only reconciliation; no production source, group
test or aggregate suite was changed or rerun.

The same exact case now also checks malformed, unknown and secret substitutions plus Make, npm, pytest and unittest
command discovery against real fixture shapes. It again passes 1/1 with zero failures or errors after rebuilding only
the test parent; the already-instrumented production object was reused. The test source, isolated binary and cumulative
configuration receipt have SHA-256 `c39df30d624ebdecc7fa7b8e1c2cc3471c919169620428270bcec4a31fb2e167`,
`c38f3f887a3883c0dc3739c7c10ac32c0a8934f2f081c9e09857e0398794e7f9` and
`51ba005f433a195cf717e7af53e206e8852492a406474aabc258302b24a17f2f`. This cumulative receipt contributes 109
lines absent from the current focused union, 60 beyond the preceding receipt, and supersedes it for the eventual
reconciliation. The published aggregate remains deferred; no production source, group test or aggregate suite was
changed or rerun.

The exact repository-command case now covers unread-language scan reporting, subtree and ranked search, wildcard
symbols, external-unit and textual-label references, file and symbol dependency/dependent queries, and missing or
out-of-project subjects. It passes 1/1 with zero failures or errors after instrumenting only `CLI.Repo` and rebuilding
its existing CLI test parent. The unchanged production source, test source, isolated binary and gcov receipt have
SHA-256 `6522c4e61a61eed889fbdc8f3a3616977e76848ef26c64b7b85ee0fa17fb58f0`,
`41efbc9686400c86555e9d239fe1a96fa67add69580124e827c3026a3b2ff89f`,
`e82246a061678bb4d70c5d03ce27f011f4e82a36bc9ea1768579085fc9d356c9` and
`5a41c0c9250aa6f26260c8ef650945302d2a992e6ecc928c081396f14be5eb2c`. The receipt adds 75 lines absent from the
current focused union. One preliminary capture assertion failed and is excluded. The published aggregate remains
deferred; no production source, group test or aggregate suite was changed or rerun.

The repository fixture is now initialized through the shipped generic template, so the same exact case also covers
verbose search evidence, file and symbol impact, short-name and directory traces, source mentions of an unknown
requirement, an entirely unknown requirement and a missing component. It passes 1/1 with zero failures or errors after
rebuilding only the CLI test parent. The test source, isolated binary and cumulative `CLI.Repo` receipt have SHA-256
`e40e6e20bbc7a3d9005a56b367348b5ee5eb869bb87cee03ad52cf2f38801636`,
`47c8fa22b6f6befbbb32ad109db34c16da9dad0ae8786191abd584eba3c45d8b` and
`79ebdd99e4e5c03a2baaad9790b2c38eb051c327e8224297e5fcc6d022856542`. The cumulative receipt contributes 162
lines absent from the current focused union, 87 beyond the preceding repository receipt, and supersedes it for final
reconciliation. A replay of the unchanged workflow case added no new repository lines and is not queued. The published
aggregate remains deferred; no production source, group test or aggregate suite was changed or rerun.

The existing exact configuration-validation matrix also passes 1/1 and contributes two previously absent
`Framework.Configurations` lines from receipt SHA-256
`6f5fcf74aa5b1f94d17f67468c0d5973f9b0606dfbea4462c6cc9a7c6d0bf2ec`; exact fingerprint, catalog and persistence
replays pass but add no lines and are not queued. The exact malformed-command-line case now covers speech, logprobs,
logit-bias, device, schema, tools, structured-part, agent and LoRA boundary conflicts. It passes 1/1 with zero failures
or errors. The unchanged `CLI.Options` source, CLI test source, isolated binary and cumulative receipt have SHA-256
`113b2e706f4bc3dc93b6620eac3f7de0f5c47062600ef3deabc207b814f934cd`,
`ff426bab2f8f2d4465bc1364b2bec208b554c95829bf1cb10cbe77c9c4a9a184`,
`31179df05389fd902469f9313d03521cbeb1b8ab7ff8f4f82eb02fdbc952f4d8` and
`18b64aae16400669b29879428be0fc102cbfec15fc2594d34b48bf80910a0ee7`. The receipt contributes 118 lines absent from
the current focused union and supersedes the earlier one-line options receipt for final reconciliation. A test-helper
capacity attempt failed before reaching the parser, and a compile-only namespace error produced no receipt; both are
excluded. The published aggregate remains deferred; no production source, group test or aggregate suite was changed
or rerun.

The configuration-validation case now also names every public scalar, per-kind limit and model-profile boundary; it
passes 1/1, but its trace is byte-identical to the already retained validation receipt and therefore adds no coverage
and is not queued separately. The malformed-command-line case now reaches repeatable-option capacities, the remaining
numeric readers, command scoping, prompt/session combinations, speech controls and resource cleanup. It passes 1/1
with zero failures or errors. The unchanged `CLI.Options` source, CLI test source, isolated binary and cumulative
receipt have SHA-256 `113b2e706f4bc3dc93b6620eac3f7de0f5c47062600ef3deabc207b814f934cd`,
`84e662a3000f277da5005bdf580a9de9255609d7cb9700f4a11d2d1e35a39fdb`,
`95265e46b8eb44fe280a5e8cfc789be94b0908c4f38c8732d601fcb0e7e52262` and
`fb2608beba76c38e44a626f50712206290e4e10b456eadb07d3246b69c284ae3`. The receipt contributes 294 lines absent from
the current focused union, 176 beyond the preceding options receipt, and supersedes it for final reconciliation. Two
command-scoping fixture drafts failed before correction and are excluded. The published aggregate remains deferred;
no production source, group test or aggregate suite was changed or rerun.

The exact repository-command case now also exercises ignored-directory discovery, a retained graph after adding a
second source file, structured tree/search/symbol rendering, verbose textual search evidence and a source file in an
unread language used as a symbol subject. It passes 1/1 with zero failures or errors after rebuilding only the changed
CLI test parent. The unchanged `CLI.Repo` source, test source, isolated binary and cumulative receipt have SHA-256
`6522c4e61a61eed889fbdc8f3a3616977e76848ef26c64b7b85ee0fa17fb58f0`,
`b9b920d32f2ff08c2d2f9779d717fd3d3a4b0454abbca27c614a826a0f93bd07`,
`533f9983ed48106dae4cdab91698028a01e558764dd216444b67d6f89241141f` and
`cedc3d49ce9cbc16e99ab0bfa12acdf3498e25487ce1478c5db989c311015811`. The receipt is a strict superset of the
preceding repository receipt: it contributes 186 lines absent from the current focused union, 24 beyond that receipt,
and loses none. A harness startup that reached no test and two preliminary output-buffer assertions are failed and
excluded. The published aggregate remains deferred; no production source, group test or aggregate suite was changed
or rerun.

The exact configuration-validation case now also checks incremental permission roots and denials, retained helper
bounds, set addition/removal, immutable initialization inputs, removal of a legacy external-agent setting, selected
model-profile retention and component-root ownership. It passes 1/1 with zero failures or errors after rebuilding only
the changed framework test parent. The unchanged `Framework.Configurations` source, test source, isolated binary and
cumulative validation receipt have SHA-256
`4aa81ed91bcf45a31b6a2ece69d854c5a3ee5ef87fc1e33842c457c588989587`,
`18350dbb05fd3dcca909166ceffcf5b65efc53df37dade5d026c3a6961c03aea`,
`fe365010caa598f89c99ae50824576db2446804d0068fed113702c66e26cc2f1` and
`c6934c2888b05bb4e5748400311277713f920d9fded49d2b01babed823e35796`. The receipt contributes 99 lines absent
from the current focused union, 97 beyond the previously queued configuration receipts, and fully supersedes the old
two-line validation receipt. Together with the discovery receipt, pending configuration evidence now covers 208
distinct omitted lines. One preliminary wording assertion failed and is excluded. The published aggregate remains
deferred; no production source, group test or aggregate suite was changed or rerun.

That expanded validation exposed a production contract defect: `profile.code_health.full` is catalogued and consumed
as the name of the mandatory verification profile, but `Plan_Change` classified it as a profile body and demanded
`LABEL: COMMAND`. The one-line repair exempts that reserved setting from profile-body parsing. The exact validation
and discovery cases both pass 1/1 against the repaired unit after rebuilding only
`Framework.Configurations` and relinking the existing isolated binary. The production source, test source and binary
have SHA-256 `325e164f7ed5b0f168332de5b19605c5f99f45e1ee40a3e4fe3e622e611931c4`,
`ad75abcc13fc9060b681f1372d832c31fecba9d760951c3da4adfe3982286a2a` and
`597efc616ad805466319a369fe3df0eb53b464d723f421594a0f8038682f6e0a`; their validation and discovery receipts are
`8bb191a7a3c12524e6475ed8ba6c31f6c468734df3efba0e161207723743df33` and
`9e43ffdbacb2cecc9e12bdf8f334edf8dd5c91bc2d9ab84ffa82fce0e1667dfc`.

The source-transition audit proves that line 1803 is the sole change from the prior
`4aa81ed91bcf45a31b6a2ece69d854c5a3ee5ef87fc1e33842c457c588989587` source and that the changed condition executes
in the passing exact case. Its carried-plus-current union is 2,458/2,615 lines (93.9962%), with 286 prior gaps closed
and 157 left; receipt SHA-256 is `d670cdfd0e11fb25be7a50b644599dd8c2389ca38398511190305503ea8fa902`.
Two preliminary fixture expectations are excluded; the failing pointer-setting run is retained as the defect
reproduction. This per-unit transition supersedes the older configuration receipts. The published aggregate remains
deferred; no group test or aggregate suite was rerun.

The expanded repository case then exposed a second production defect: `/impact .` rendered its change summary but
subsequently called `Ada.Directories.Exists` with an empty path, while nonempty project-relative impact paths were
also read against the process directory instead of the selected project. Four path uses now resolve through the
request's project directory. The exact case covers requirement/file trace edges, a missing linked file, linked and
unlinked requirements, directory and project-root impact, plus search and tree in a directory with no project state;
it passes 1/1 with zero failures or errors after rebuilding only `CLI.Repo` and relinking the already compiled test
parent. The production source, test source, isolated binary and exact receipt have SHA-256
`50906d224971be584a62f7fb1e24fbaa1b3b5671e2f32d5893d592b5877b6aab`,
`31d6ccadd495c7df1369c5fb33760bc1ac9ee41b700a01911f0879a7ae64bf95`,
`8b2a55196ca3bd3843765a9f7a20f4263ab55b25700d106c61a644a68e8afd28` and
`07d8bc63053f68d040224a23a6e1c8a07fb30dd3ff25a3a500132d47f90be4b7`.

The Repo source-transition audit maps the three continuation lines and four replaced statements explicitly, proves
the new receipt retains every mappable line covered by its predecessor, and requires current execution for all six
replacement executable lines. One formerly associated emitted line disappears and the current universe grows by one
to 1,234. Its carried-plus-current union is 1,055/1,234 (85.4943%), closes 250 baseline gaps and leaves 179;
receipt SHA-256 is `69455f07d731204d0f8cf9046f452a0ef6c4bf1eea34b37d98ca4f35a937eefe`.
The failed `/impact .` run is retained as the defect reproduction; an intermediate style-rejected compile produced
no accepted binary or receipt. This per-unit transition supersedes the older Repo receipt. The published aggregate
remains deferred; no group test or aggregate suite was rerun.

The same exact repository case was extended once, without changing production, to cover an unreferenced symbol, a
missing linked test file, impact through a source naming twelve requirements, and a document added after the retained
graph scan. It passes 1/1 with zero failures or errors after rebuilding only the changed CLI test parent. The unchanged
production source, final test source, isolated binary and cumulative exact receipt have SHA-256
`50906d224971be584a62f7fb1e24fbaa1b3b5671e2f32d5893d592b5877b6aab`,
`649b8881fe9564c3fae6f5fa731bf259c01c78384ca02b76452c7ea98bcff1b5`,
`0b57380e0434a2d29607d050cb0cc72b0a832d2687c29962bc32815e77139796` and
`79837a27e7ff069221e8b2c4931aa5ba0e4d833474b031cd1f0e87f983393d04`. Reapplying the existing source-transition
audit raises the carried-plus-current union to 1,070/1,234 lines (86.7099%), closes 265 baseline gaps and leaves 164;
the superseding transition receipt has SHA-256
`60b7a58f12ea75c676951b7050f7b480a417de7d663be7ae400ff7f969cc4b82`. The published aggregate remains deferred;
no production rebuild, group test or aggregate suite was rerun.

The exact shared-selector case now covers the remaining public decoding variants, direct numeric selection, empty and
completed selectors, q/interrupt cancellation, universal-language filtering, bounded empty/detail layouts, terminal
reply and typed-key parsing, and dictated-text insertion/refusal. It passes 1/1 with zero failures or errors after
rebuilding only the changed CLI test parent and instrumenting only the unchanged `CLI.Choosers` unit. Production
source, test source, isolated binary and receipt have SHA-256
`f31f4c59bc61629ed908daeae5591e1b9dc2e8c387b027850a12eb59eea4c72e`,
`4274a01900bb4ab6509134a7b7d1715017babed920859c5e892aa5db3f46a388`,
`b50dc82065260c50ea86a2601a04785717b99a2de2be7b3103c57b8022067906` and
`c77e03d85d3d6856793c7f7992a0317b8c31f94c7feb7e22f46adfe57bdac072`. The receipt contributes 21 lines absent
from the current focused union. The zero-test invocation caused by an omitted suite prefix is excluded. The published
aggregate remains deferred; no production source, group test or aggregate suite was changed or rerun.

The exact repository case was then extended with an unread-source scan and the remaining missing-subject forms for
symbol, dependency, user and trace queries. It passes 1/1 with zero failures or errors; production remained unchanged
and only the CLI test parent was rebuilt. Production source, final test source, isolated binary and cumulative receipt
have SHA-256 `50906d224971be584a62f7fb1e24fbaa1b3b5671e2f32d5893d592b5877b6aab`,
`8a3a8e09b02aac0174df8ff9133b28b01d2582e81ae89d1d58bcae1ecac72ac7`,
`181030e0185676c0c0777afbc481204ffbb15f27aa1aee4ae499d62ea46dce88` and
`85fd25282c251f36531e86559eefccf74a60cecbe38ba8fc29d119d4b15e65bb`. The refreshed source-transition union is
1,080/1,234 lines (87.5203%), closes 275 baseline gaps and leaves 154; receipt SHA-256 is
`7fbbce9f883c6c6f60b82b5acc14dc1862953c98432828a6c4c87b9453167caa`. One preliminary assertion that expected a
live error-stream diagnostic in captured stdout is excluded. The published aggregate remains deferred; no group test
or aggregate suite was rerun.

The exact repeatable-bootstrap case now also scans authored requirement labels, Markdown links and emphasis, Unicode
separators, acceptance checklists, continued lists, completed work, generic decision-table headings and long to-do
headlines. It passes 1/1 with zero failures or errors after rebuilding only the changed framework test parent and
instrumenting only the unchanged `Framework.Bootstrap` unit. Production source, test source, isolated binary and
receipt have SHA-256 `de67635e79b79e4ac66e0ceb28d8b2bb3c559188f698d689d28f852938aaeb51`,
`d895f90845ad79a1da911d7fe8ff9cb4726502daa21b6500e81ee51d4479525d`,
`f9653f6ac85a6b0f5bb59f5c84740d851c542e4e4019806d9cd015d32f50a744` and
`34ea3d66fddf6db7b615e9c963afef211b6e89dd3687e7b8450c3a11a32f2683`. The receipt contributes 40 lines absent
from the current focused union. One preliminary over-specific output-count assertion is excluded. The published
aggregate remains deferred; no production source, group test or aggregate suite was changed or rerun.

The same exact repeatable-bootstrap case now also verifies candidate rejection when authored work disappears,
retention of a checked to-do as completed work, classification of prose architecture as a specification, and ADR
supersession. It passes 1/1 with zero failures or errors after rebuilding only the changed framework test parent,
instrumenting only the unchanged `Framework.Bootstrap` unit and relinking the existing isolated binary. Production
source, final test source, isolated binary, raw counter and clean cumulative receipt have SHA-256
`de67635e79b79e4ac66e0ceb28d8b2bb3c559188f698d689d28f852938aaeb51`,
`e08e205d89135558e3e8cb1af582c1953f771f13b713903e81d93aa9130a342f`,
`eabba4c9a5633891f0cbdf60e0e6b7c8082e3dd0bbc1c23811b7fadb3704281c`,
`6a40f548b947fff41c72244596ac3a760c53e552aa4494420152db6a85c5b83c` and
`e9d2e997cc54ed8a389917389d0bcf27bee2ad43826daba51a306f715ed6212a`. The receipt covers 74 lines absent from
the last published aggregate and contributes 34 additional lines beyond all previously queued evidence. An initial
extraction selected an older nested counter and is excluded; the accepted counter and notes have identical stamps.
The receipt is queued for the single final reconciliation. The published aggregate remains deferred; no production
source, group test or aggregate suite was changed or rerun.

An isolated opt-in terminal acceptance case now exercises bare `/work` as a person uses it: Escape cancels without
changing task authority, Enter runs the leading `all` choice, Down and Enter select one ready task, the final ready
task runs without another prompt, and a blocked-only project explains that no work is ready. The case passes 1/1 with
zero failures or errors in a real PTY; ordinary suite runs skip its key-driven body unless
`MODEL_RUNNER_TEST_INTERACTIVE_WORK=1` is explicitly set. The unchanged `CLI.Work` production source, final framework
test source, isolated binary, raw counter and clean receipt have SHA-256
`c8124c4bbbc1efdf72f9c46775ac96e7bc570be1c9fc83b38f7f06ec94ab4a70`,
`ab69bf5d2c06ee6dda0d84f2650d063d398446ed0e1fd33b66601bbf0924ae7f`,
`e984780f0aeddc6ddc34403d8f1e426b195ca8577d66d3c82100d4ab5fbfc0b9`,
`53c9210c465cbc2f7c27d6e6515bfcdf745e5915e6f6d0ece0850c00f817e715` and
`bc4c664f96d7baed34fddd5d37a883c6c8739eb9b6ebb48ef7f6d2f88fd8705b`. The receipt contributes 89 lines absent
from every previously queued receipt. One broad terminal run exposed an unrelated terminal-sensitive assertion and
two preliminary isolated runs exposed the fixture path as relative; all three failed counters are excluded. The
accepted fixture uses an absolute disposable project path and asserts the final complete and blocked states. The
receipt is queued for the single final reconciliation. The published aggregate remains deferred; no production
source, group test or aggregate suite was changed or rerun.

The accepted terminal run's other matching counters were audited without rerunning it. Only the unchanged
`CLI.Project_Commands.Run_Line.Route_Work` child adds coverage: its retained parent receipt has SHA-256
`16f89a1b5517c8869fa8868b91d0b75db633c45e0cd5a65bb06dfffceca075f4` and contributes three previously uncovered
lines, the dispatch into interactive work and its successful return. Counters for the other already-instrumented
unchanged units add no line beyond queued evidence and are not retained. The published aggregate remains deferred.

The exact repeatable-bootstrap case was extended once more, in one batch, to qualify uncommon public scanner forms:
an orphan acceptance criterion, a requirement title followed by its statement, numbered criteria, non-normative
labelled and requirements-list items, labelled and unlabelled neighbouring boxes, repeated list-leading requirements,
numeric and explicit decision labels, retired and completed statuses, and Markdown and AsciiDoc ADR documents. It
passes 1/1 with zero failures or errors after rebuilding only the changed framework test parent and relinking the
existing isolated binary. The unchanged production source, final test source, isolated binary, raw counter and clean
receipt have SHA-256 `de67635e79b79e4ac66e0ceb28d8b2bb3c559188f698d689d28f852938aaeb51`,
`e5f2cb614feb6f53941b0d94c17039de43181406cef2990a93bf2b164053735f`,
`7bd13efd4e972ac0ae56f86aa12610623503ab7d472a2eeb49f92123377ceed0`,
`2d4f9899bc8c13638ec4022da29239c369923c0c928a3a56b793a2e7b8365e87` and
`0e2e4522bb2372e5f8d91ff26274589e21ba89a7d779ae6e46f454408b57ff41`. The receipt covers 129 Bootstrap lines
absent from the last published aggregate and contributes 55 additional lines beyond all previously queued evidence,
leaving 344 Bootstrap gaps. It is queued for the single final reconciliation. The published aggregate remains
deferred; no production source, group test or aggregate suite was changed or rerun.

That repeatable-bootstrap case was then extended in the same changed test parent to prove source identity and
lifecycle: an unchanged statement follows a missing old path, a duplicate statement whose old source still exists is
reported without duplication, a matching user requirement is adopted under its existing identifier, and a vanished
document containing two accepted requirements yields one explicit retirement diagnostic. Separate scanner fixtures
also reach dated and labelled decisions, repeated list-leading requirements, and labelled/unlabelled neighbouring
boxes. Its corrected exact run passes 1/1 with zero failures or errors. The production source, final test source,
isolated binary, raw counter and clean receipt have SHA-256
`de67635e79b79e4ac66e0ceb28d8b2bb3c559188f698d689d28f852938aaeb51`,
`e34586f32985504e98805fb7ac45ddbaea188692ee02a7bfdb4e5878a04932e2`,
`65c1d72cd360733f942462da41bf29264b03890f8389eb7ac020aa9905543733`,
`64946cc5262e38dc0f2bfe74b1c6a54057cfd242b390ee296196fc5c2a2025e7` and
`7ac54aa2f030a20f2855197f7fc03256b3b388b14961693bf692c7146eb084a8`. The receipt covers 196 Bootstrap lines
absent from the last published aggregate and contributes 67 beyond the preceding queued repeatable receipt. One
compile-only helper-scope error and one candidate-state fixture assertion are excluded; neither produced eligible
evidence.

The exact Bootstrap policy case separately proves wildcard directory components across two package roots and an
absent wildcard base. It passes 1/1 with zero failures or errors against that same binary. Its raw counter and clean
receipt have SHA-256 `76e276622662497c2144e1940d09d563093fe3efdec0fee9b787ca83b3a30521` and
`fe8105fc86312a3945e26f60157cc26e0fdbdf09bc9b7aa329b66def9143b343`; the receipt contributes another 15 lines.
Together the two accepted receipts reduce the deferred Bootstrap gap from 344 to 262 lines. Both are queued for the
single final reconciliation. The published aggregate remains deferred; no production source, group test or aggregate
suite was changed or rerun.

The exact authority-command case now also qualifies chained governing decisions: a successor explicitly overrides
both configuration and its predecessor, retiring the predecessor passes authority to the successor, retiring the
last ruler leaves its materialized value in configuration, and superseding another ruler retains the old/new
standings while giving the replacement the command needed to carry the ruling on. The corrected case passes 1/1 with
zero failures or errors after rebuilding only the changed framework test parent. The unchanged `CLI.Intents` source,
final test source, isolated binary, raw counter and clean receipt have SHA-256
`8e770621d4f21b8714d6be00be25b1a65232813ec94ef1f3c0a281ab13f06a10`,
`68e1a4273cb68c9e1231cad2e0867ef2cf009934b63a0dd978f3ed2158e17ef5`,
`b8410e17dd6f2c59396eb7fda251e2673042b778e80ddfd6b74df110f40c70c9`,
`5ffd95b4540df9f02a133b8f114d94a6bd5d64231d677fbae80ff3c41d35e69c` and
`56d50638c4e96399ff73161c123780a11f564d23184a2cbfebf164de72ee1f21`. The receipt contributes 29 lines absent
from every previously queued receipt, reducing the deferred `CLI.Intents` gap from 484 to 455. Two preliminary
authority-set expectations failed and are excluded. The same accepted PID's `CLI.Project_Commands` counter adds no
line beyond queued evidence and is not retained. The published aggregate remains deferred; no production source,
group test or aggregate suite was changed or rerun.

The exact session-work command case now also exercises requirement verification, test/dependency/component/evidence
link and unlink forms, invalid component rescoping, and supersession by a candidate replacement. It passes 1/1 with
zero failures or errors after rebuilding only the changed framework test parent. The unchanged `CLI.Intents` source,
final test source, isolated binary, raw intent counter and intent receipt have SHA-256
`8e770621d4f21b8714d6be00be25b1a65232813ec94ef1f3c0a281ab13f06a10`,
`bbbbaf59e49dfbe4172baa041082dd4fef0d2fd893f3f7b6b30bc57eef23c535`,
`2ac503e8834089593f24ffc31624a5324fa47d48b0301a1e27a6ce86b42b9205`,
`9a36ed0f9381d4f3c7fcaf6c408f7ab0487f18d3b78628c3b4642d08c51f74fd` and
`a1ab8972ff7c66448405620a9a55e61cb5fbe4b28d46aee0c14970ece8a70d18`. That receipt contributes five
`CLI.Intents` lines absent from the last published aggregate.

The same accepted PID's `CLI.Project_Commands` counter and receipt have SHA-256
`228be1bc1d0ff3190ee848ac47c88fd9a2674f59ab03a8fe8b1f2443794d861b` and
`6f6d40addd523b6c5440578228380f92fa6af56f080df03e393b4ed87269dc98`. Its multi-unit receipt contributes 53 lines
absent from the last published aggregate: 42 in the check route's direct verification path, nine in intent routing and
two in the parent dispatcher. Both receipts are queued for deduplicating final reconciliation. The published
aggregate remains deferred; no production source, broad group or aggregate suite was changed or rerun.

The unqueued `CLI.Options` receipts were audited before reuse. Rebuilding only the current CLI test parent and
replaying the exact malformed-command-line case passes 1/1 with zero failures or errors, but its clean receipt is
byte-identical to the already queued cumulative options receipt, SHA-256
`fb2608beba76c38e44a626f50712206290e4e10b456eadb07d3246b69c284ae3`. The unchanged production source, current
test source and relinked isolated binary have SHA-256
`113b2e706f4bc3dc93b6620eac3f7de0f5c47062600ef3deabc207b814f934cd`,
`8a3a8e09b02aac0174df8ff9133b28b01d2582e81ae89d1d58bcae1ecac72ac7` and
`358860666f95ec1a0d2550878fa9b16165e0fe00ccc03730c928fcb0f2181cde`. Four larger unqueued options receipts lack
an accepted-run provenance and are excluded rather than inferred from their counters. This audit adds no coverage,
does not change the queued evidence set, and leaves the published aggregate deferred.

A new exact session-tool case exercises the real agent/tool boundary with rooted paths: the project root, paths under
the project's own directory name, recovery of an existing project suffix, rooted writes into an existing source
directory, and refusal of an existing host path outside the project. The expanded case also sends graph search,
symbol/dependency, partial/text search, observation and affected-check calls through the same project-aware tool host;
it also proves top-level rooted writes, protection of the verification command, and valid Code Health host
initialization. A bounded reviewer child then receives a typed contract with its named source input through the same
host. Its final run passes 1/1 with zero failures or errors after rebuilding only the framework test parent.
The unchanged
`CLI.Project_Commands` source, final test source, isolated binary, raw counter and clean receipt have SHA-256
`896bf499e01d328f7c29d2499274eb89169f4bb6a877bd6267b9693bb9a4d9cd`,
`e7f1fb1e44a254d207f684d05b61e610a7dcf79404bc70cd3f8ba4bd24ad0913`,
`5ae8f1b8f2e55ff720ed256acb95d1404edec2a845f93b7d23717c02a73d6ca5`,
`3c702083b0271b318fc6531d7c919d834e1d1a7c04885947ff51fe8cdaeaa456` and
`cadf542fe91e14d90feae90aac5f685a9bb8a4e06f52feb735ecec0a0726eb22`. The cumulative receipt adds 196 parent-unit
lines beyond all previously accepted evidence, reducing its deferred gap from 761 to 565 and superseding the earlier
accepted receipts from this case. The initial implementation-kind fixture and two incomplete Code Health
configuration drafts were rejected before the intended behaviour ran; their counters are excluded. The cumulative
receipt is queued for the single final reconciliation; the published aggregate remains deferred.

The exact pseudo-terminal selector case now also drives the public session editor inside the instrumented test
partition. It covers the background notice path, a history-backed ghost accepted with Right, Home/End/Delete and
word/line editing controls, completion expansion and described ambiguous candidates, modified-Enter multiline input,
bracketed pasted tabs and line breaks, history navigation, and Escape cancellation. The corrected case passes 1/1
with zero failures or errors after compiling only `tests_main.adb` and `tests-framework_cases.adb`, then recompiling
only the latter for the final timing correction. The unchanged `CLI.Choosers` source, probe source, final framework
test source, isolated binary, editor-child raw counter and clean receipt have SHA-256
`f31f4c59bc61629ed908daeae5591e1b9dc2e8c387b027850a12eb59eea4c72e`,
`d071c7da50aa0839fd47b069b9a3c940469e055a7d3c347bf1cea3369b91ca79`,
`b99b9bfd53df03aa87c32f6fc865bcea25275c30bae075e85e9a09820bd0aa95`,
`38bf7db3aacf1bbb8e1c79ddd89db6002ef05ab657dd1877dcd22a8142411166`,
`81e33444457d2b718a233d61757ba0c1893b6c894ce839b0ec351008221d23ec` and
`af3d82945f5760af60cf8645f6af7d26ddd5e4351cfc2cb3f1f86ae9f4d6f1eb`. The editor child contributes 118
`CLI.Choosers` lines absent from all earlier accepted evidence, reducing its deferred gap from 635 to 517. The passing
case's six other process counters add no new line and are not retained. A routine-only selector matched zero tests, an
earlier normal-production editor run added no eligible line, and the first probe draft failed its ghost-timing
assertion; all are excluded. The clean editor receipt is queued for the single final reconciliation, and the published
aggregate remains deferred.

The same reconfiguration case now additionally normalizes an existing bootstrap path, checks all three executable
admission repair forms, retains an explicitly unread custom scalar, reports a missing permission root, evaluates a
role permission while a task remains refused by its kind, and compares project child grants with the global bounds.
It still passes 1/1 with zero failures or errors after rebuilding only `tests-framework_cases.adb`. The unchanged
reconfigure source, final test source, isolated binary, raw parent counter and cumulative receipt have SHA-256
`abc3ea750e939f03a2ab22822773926a0c43e212cb0bd8f89923a901c574919c`,
`1b6c6cd9d02225ea14b8ae3892819a6bdeb1cdbcecf0ac52b6bc99345cf0f9a7`,
`ee1f236c730999231acfd5c504e4a93b980a1c75c7c64b848235a6a35baa72b6`,
`9a78b53ca93ca4fe5fa6b1fc0cbe8fe22983f12cea6e1fb513f2389114df767d` and
`6f347fe56df19985a2a7b42bf220b07798841592579fbb52b67e5fad87d74e51`. It adds 12 reconfigure lines beyond the
preceding accepted receipt, reducing the deferred gap from 114 to 102. This cumulative receipt supersedes the earlier
reconfiguration root in the final queue; the published aggregate remains deferred.

The exact pseudo-terminal case now also exercises the public confirmation and short-line readers after the session
editor: retrying an unrecognized answer, accepting `yes`, refusing a command typed in place of yes/no, deleting a
character before Enter, and the Escape, interrupt and end-of-input outcomes. The case passes 1/1 with zero failures
or errors after rebuilding only `tests_main.adb` and `tests-framework_cases.adb`. The unchanged `CLI.Choosers`
source, final probe source, final framework test source, isolated binary, editor-child raw counter and clean receipt
have SHA-256 `f31f4c59bc61629ed908daeae5591e1b9dc2e8c387b027850a12eb59eea4c72e`,
`ccf8d7eb31a146380fa5114e5872bb948d5880304a3ebdd8e06a85e17e5bb2a6`,
`1778c2344f7fb1ce07b405a1295a6383c0fbaaf63e04749a4901bdba5d45ab6f`,
`e6ffe7a02ba540e139508e7e99467b7d631b960539d25843646a1508c8589807`,
`fc381b215c24fcba447085a9ac132e3be7881f707dc47caec36357e631fcec3e` and
`71557206adeae0153721ccede633ebea9f5be783e296989ce10023602ded14d2`. The cumulative editor-child receipt adds 52
`CLI.Choosers` lines beyond the earlier accepted editor receipt, reducing its deferred gap from 517 to 465. The
passing case's six other process counters add no new line and are not retained. The receipt is queued for the single
final reconciliation; the published aggregate remains deferred.

The exact reconfiguration-integrity case now also exercises policy diagnostics before confirmation: a bootstrap
source pattern matching no document, source grants widened by added roots and removed denies, effective kind grants
clipped by project grants, ready work refused when source access is removed and restored through inheritance,
project/global child-creation bounds, and lease and token budgets too small for the configured work. The final case
passes 1/1 with zero failures or errors after rebuilding only `tests-framework_cases.adb`. The unchanged
`CLI.Project_Commands` parent source, unchanged reconfigure subunit source, final test source, isolated binary, raw
parent counter and clean multi-file receipt have SHA-256
`896bf499e01d328f7c29d2499274eb89169f4bb6a877bd6267b9693bb9a4d9cd`,
`abc3ea750e939f03a2ab22822773926a0c43e212cb0bd8f89923a901c574919c`,
`4c331e7a9e367dbf803923e16f48d817f6573e57475569a9d7ae6aa45ef28809`,
`063236ce359c1b3ca60fcd531d503532559d6597dd636d1897b597b2be0fc964`,
`15a0fdc3c918e053170af20e3472b0d8a27555edcaecf4ba9161f8c7e224a432` and
`207477a166aae97d11e173aeaf4369f1c08bfba457ce04132d776fb9e22d8741`. The receipt contributes 197 lines in the
reconfigure subunit absent from all earlier accepted evidence, reducing its deferred gap from 311 to 114. The
unchanged case's initial no-gain receipt, one compile-only declaration-placement error, and two storage-normalization
assertion drafts are excluded. The clean receipt is queued for the single final reconciliation; the published
aggregate remains deferred.

The same exact reconfiguration-integrity case now also covers component-topology diagnostics: nested component
roots are reported before confirmation, and removing a listed component identifies the accepted task left naming
it. The corrected case passes 1/1 with zero failures or errors after rebuilding only
`tests-framework_cases.adb`; the two earlier drafts that treated `inherit` as component removal are excluded. The
unchanged `CLI.Project_Commands` parent source, unchanged reconfigure subunit source, final test source, isolated
binary, raw parent counter and cumulative receipt have SHA-256
`896bf499e01d328f7c29d2499274eb89169f4bb6a877bd6267b9693bb9a4d9cd`,
`abc3ea750e939f03a2ab22822773926a0c43e212cb0bd8f89923a901c574919c`,
`9643fca3c063d48dfe6f5523c5db5a84477e9510e6c9a5117592a6cf50e3702e`,
`67af995be8069a36b83271661a8b1992be6c24d72bcdded8f4266ca746647e48`,
`863af50d355d55ea3d720bea506e0318e19b8424c5063a26d31269e68c30b86b` and
`3289156a38c8a4080e8b3c406e76b95c2fd30c21c1e686c86af4ef1554fd2b9b`. The cumulative receipt adds 30
reconfigure-subunit lines beyond the preceding accepted receipt, reducing its deferred gap from 102 to 72 and
superseding that receipt in the final queue. The published aggregate remains deferred.

The exact work-command authority case now also proves that naming blocked, failed, rejected or cancelled work does
not implicitly accept it or invoke another agent, and distinguishes the next-step guidance for one failed task,
blocked work to take up, and a plan with no runnable work. The corrected case passes 1/1 with zero failures or
errors after rebuilding only `tests-framework_cases.adb`. The first draft incorrectly expected `/work` itself to
accept blocked work; that failed run and counter are excluded. The unchanged `CLI.Work` source, final test source,
isolated binary, raw counter and clean receipt have SHA-256
`c8124c4bbbc1efdf72f9c46775ac96e7bc570be1c9fc83b38f7f06ec94ab4a70`,
`295e96b39adfc9770482be14c0da2a2fc3291bcdb36a6ecbd506d30bc796d5b0`,
`550f82dc7b7c9de49572ee22947725a2f4a30d4545296852bb77ecf53baabeb9`,
`6014ecad1ad64c5dfe6ccaa2145b9c7e280cf59ea131bc288fb512d702dc082c` and
`d2487693c0b62eb084f4432e2c2246b4d8602c0dc52fbf18f18832d94e8543c2`. The receipt adds two `CLI.Work` lines
beyond all earlier accepted evidence, reducing its deferred gap from 580 to 578. It is queued beside, rather than in
place of, the earlier interactive-selector receipt; the published aggregate remains deferred.

The existing exact interactive-command case was replayed against the current source after instrumenting only
`model_runner-cli-interactive.adb` and relinking the isolated test binary. It passes 1/1 with zero failures or errors
and covers help, settings, context, reset, invalid UTF-8, oversized input and system-message handling. The unchanged
production source, unchanged test source, relinked binary, raw counter and clean receipt have SHA-256
`ed8bfe8e876153e5758a746fb21e133fcf91eb19ac20c842dc29047ef7725052`,
`8a3a8e09b02aac0174df8ff9133b28b01d2582e81ae89d1d58bcae1ecac72ac7`,
`6004c0da891d482305959f951e3cdc951a1f403e77f1696fb290c38e9b7eca4b`,
`e214275f0c6707cc63c9c89c0e1ad2cce6c7d1d8fd0bc5cd8043ab4878f7515b` and
`5b7bfd4dcb70a437886aab5bd59819cac3002e4575da210997a86049a07e4612`. The receipt adds seven `CLI.Interactive`
lines beyond all earlier accepted evidence, reducing its deferred gap from 596 to 589. A guessed prefix that matched
zero tests and the first passing run made before this production unit had coverage notes are excluded. The clean
receipt is queued for final reconciliation; the published aggregate remains deferred.

The same exact interactive-command case now drives every documented project-command help topic (`init`, `task`,
`work`, `req`, `decision`, `spec`, `accept`, `reject`, `git`, `result`, `reconfigure`, `config`, `state`, `check`,
`bootstrap`, `instruct` and `obs`), plus near and unknown help names. It passes 1/1 with zero failures or errors after
rebuilding only `tests-cli_cases.adb` and relinking the isolated binary. The unchanged `CLI.Interactive` source,
final test source, isolated binary, raw counter and cumulative receipt have SHA-256
`ed8bfe8e876153e5758a746fb21e133fcf91eb19ac20c842dc29047ef7725052`,
`1966e06c73b3d82e95dbf7a3597caf218085cf9fc884b66997e5143bb55ff178`,
`08739d14a1af2b430b98d37c3eefe1bafee376d296dc574145dcb282d5d7f189`,
`06851c0b2161027ddd21bce3e4817469ce9b6b6c9ec9ea39034705dab0a79749` and
`1059ec55a2c01c6d70206de13f201e2cf027c2f990cebfb0af9cdd7e3996ad11`. The cumulative receipt adds 64
`CLI.Interactive` lines beyond the preceding accepted command receipt, reducing its deferred gap from 589 to 525
and superseding that receipt in the final queue. The published aggregate remains deferred.

The exact redirected-input interactive case now also gives `/tools` a caller-supplied definition and proves that its
name, description and top-level parameters are rendered. It passes 1/1 with zero failures or errors after rebuilding
only `tests-cli_cases.adb` and relinking the isolated binary. Two test-only JSON literals failed to compile while the
Ada quoting was corrected; neither produced a runnable binary or counter. The unchanged `CLI.Interactive` source,
final test source, isolated binary, raw counter and clean receipt have SHA-256
`ed8bfe8e876153e5758a746fb21e133fcf91eb19ac20c842dc29047ef7725052`,
`1919e73f22764622fb20ebc6343ef0f2f6feccc845f971c24270b9861958e4de`,
`0be6c2e8f6725c60552da52d2e97778aca056bf3eaba463975e2214ca5ffaeca`,
`c3a63cb5dfe22ca19369a85c8e0171be75050ce87191eb75f22d3b981707a44f` and
`632d7ddb2aaba3b5e6a03cdb4cebfa08e7dd0dedee44efa463d87498a3dd68ae`. The receipt adds 64
`CLI.Interactive` lines beyond all earlier accepted evidence, reducing its deferred gap from 525 to 461. It is queued
beside the help receipt for final reconciliation; the published aggregate remains deferred.

The same exact redirected-input case now also proves the validation surface for `/save`, `/load` and `/model`
(missing paths and trailing operands), all three `/plan` outcomes, and no-op `/compact`. It passes 1/1 with zero
failures or errors after rebuilding only `tests-cli_cases.adb` and relinking the isolated binary. The unchanged
`CLI.Interactive` source, final test source, isolated binary, raw counter and cumulative receipt have SHA-256
`ed8bfe8e876153e5758a746fb21e133fcf91eb19ac20c842dc29047ef7725052`,
`4f6fe9571b53804f94fed91657b7e08b39560d55db79d2513da7860157521179`,
`d2ac80cc89ab4084697ce283648edcf3534fb319699495890df7db039b202438`,
`d21d152d6a67164eff16cd12ab247a8c075d79f087b2d4a82cf3bfb135abf0d0` and
`8b0b664d5e527a032aa10d183b35e34aa92f4258b1bf7f5154d83701f291e19c`. The cumulative receipt adds 47
`CLI.Interactive` lines beyond the preceding accepted tools-display receipt, reducing its deferred gap from 461 to
414 and superseding that receipt in the final queue. The published aggregate remains deferred.

The same exact redirected-input case now also proves that `/tool` refuses a result when no tools are offered, when
the result text is absent, before any assistant turn, and after a plain assistant reply with no unanswered call. It
passes 1/1 with zero failures or errors after rebuilding only `tests-cli_cases.adb` and relinking the isolated
binary. The unchanged `CLI.Interactive` source, final test source, isolated binary, raw counter and cumulative receipt
have SHA-256 `ed8bfe8e876153e5758a746fb21e133fcf91eb19ac20c842dc29047ef7725052`,
`ecf4856239d91ed25d8133f65a13bb1a8a923b1a94c25f4b972d5ea961f922f7`,
`1c1c3096594a53223a1b9efeba44fe7435cf83a1f97c1bbbd79803d5bfef0528`,
`ee08f1b45c0879c61b53a804fe8437ea6bd95b9354651e9cb7eab3febf35a7c5` and
`2e137c5f19ecf44815f071a82e2c1845ca4798ffffeef37312e24dc5cf598b21`. The cumulative receipt adds 13
`CLI.Interactive` lines beyond the preceding command-validation receipt, reducing its deferred gap from 414 to 401
and superseding that receipt in the final queue. The published aggregate remains deferred.

The same exact redirected-input case now also saves a real conversation, resets it, loads the checkpoint back and
cleans up the temporary file. It passes 1/1 with zero failures or errors after rebuilding only
`tests-cli_cases.adb` and relinking the isolated binary. The first assertion draft compared rendered messages with
unexpanded localization templates; its failed run and counter are excluded. The unchanged `CLI.Interactive` source,
final test source, isolated binary, raw counter and cumulative receipt have SHA-256
`ed8bfe8e876153e5758a746fb21e133fcf91eb19ac20c842dc29047ef7725052`,
`c5831d708c48b133fae731d0c30a99d4de214d7309e5a6c2a984fe84abecbe27`,
`aea03de40369ecbd96429220ca351c379a58d574f8d2d8976ae2dbf8dea2d849`,
`c15e1718064147cf3626657b59c02b7e6bbd2a71cdbe97c40fb98b5b267d3377` and
`466652f91710d7dd1b37abc59c6a1f2cd69826b7eae66fa7ca066869f7a3d52a`. The cumulative receipt adds 15
`CLI.Interactive` lines beyond the preceding tool-result receipt, reducing its deferred gap from 401 to 386 and
superseding that receipt in the final queue. The published aggregate remains deferred.

The existing exact initialization lifecycle case was replayed after instrumenting only `model_runner-cli-init.adb`
and relinking the isolated test binary. It passes 1/1 with zero failures or errors across rollback of an unwritable
project, shipped-template creation, duplicate initialization, bad templates and inputs, confirmation policy,
existing Alire applications and libraries, an unreadable manifest, and Makefile test detection. The unchanged
production source, unchanged test source, isolated binary, raw counter and clean receipt have SHA-256
`aeb0936d4a67f56d246be03c9cbb78563307d67e839173bc5181950eaa59ef11`,
`c5831d708c48b133fae731d0c30a99d4de214d7309e5a6c2a984fe84abecbe27`,
`3df3a13ad88fc890823aedf6413668f36d77a2844b9a599557571f884168b463`,
`ba7a863354cab02aec77820e0e88e286acb0bc6812ce215652651e41433b8704` and
`6ca0f07aa2cc7e6322275bbaf9918603d92b322e2487997557118a739e7638fc`. The receipt adds 12 `CLI.Init` lines
beyond all earlier accepted evidence, reducing its deferred gap from 308 to 296. It is queued for final
reconciliation; the published aggregate remains deferred.

The exact MiniCPM-V resampler case now also proves that opening refuses a missing learned-position bank, missing
query rows, a key/value projection whose input width is smaller than the vision encoder, a missing patch tensor,
and block-aligned query rows in an unsupported tensor format. It passes 1/1 with zero failures or errors after
unique compiles of only `tests-vision_cases.adb`, each followed by bind and link with compilation disabled; the
already instrumented `model_runner-vision.adb` object was unchanged. The production source, final test source,
isolated binary, raw counter and clean cumulative receipt have SHA-256
`9eb336ae73b3c4f14ede2ad53664de8f532981d3dae5619a67ce703091618771`,
`6c4ba05c544c230a03b6009a7e63fd62264517193d1910cface88bc935c4f5c0`,
`6c1f569de3b9f18a297d68a42ff5f1cd9f50303cf399e096f89e2010db763f1b`,
`d656a9c05ddbc9681f0a293506949d29edae006690fa7834020c3a7883026a35` and
`d12c5c5b1d68a461630e98cb4842b3ed601411719e13a1b1c9b22c0363ca32dc`. The cumulative receipt adds 22 distinct
`Vision` lines beyond all preceding accepted evidence, reducing its deferred gap from 473 to 451 and superseding
the earlier 13-line receipt in the final queue. An earlier replay of the
unextended case passed but added no accepted line. The first new assertion incorrectly treated the query tensor's
own row count as an independently constrained field; its failed run is excluded. Two unsupported-format drafts
were rejected earlier by the GGUF parser because the patch tensor's first axis could not carry Q8_1 blocks; their
counters are also excluded. A project-path correction started a broader scratch rebuild, which was interrupted as
soon as unrelated units appeared and is not acceptance evidence. The clean cumulative receipt is queued for the
single final reconciliation; the published aggregate remains deferred.

The exact MiniCPM-V 4.6 reference case now also proves that opening refuses a missing or short learned-position
bank, a merge scale other than the architecture's two successive two-by-two merges, and a missing windowed-merger
widening tensor. It passes 1/1 with zero failures or errors after a unique compile of only
`tests-vision_cases.adb`, followed by bind and link with compilation disabled; the instrumented Vision object was
unchanged. The production source, final test source, isolated binary, raw counter and clean receipt have SHA-256
`9eb336ae73b3c4f14ede2ad53664de8f532981d3dae5619a67ce703091618771`,
`f5abcf72f7cf671f4a3d576966e7e951f48cb0ade6a600625cfe5de67e6640cd`,
`09a05328053bd4d6e0bc54dc1e96362bb4e8deed45e0d1752d893485219d61dd`,
`7a76fb77bab59955e5665c7d932f85e30ace8f9f7606f300cc6b57d535266a3c` and
`0f493aa6a4921397af4b0c667367001e67343f56c163b1ffd7e6ba3818f2cc5e`. The receipt adds 15 distinct `Vision`
lines beyond all preceding accepted evidence, reducing its deferred gap from 451 to 436. It is queued beside the
cumulative resampler receipt for the single final reconciliation; the published aggregate remains deferred.

Three exact Qwen runs now cover architecture-specific metadata and shape refusals. The Qwen2-VL reference case
proves that an explicit SiLU feed-forward is rejected. The main Qwen3 case proves that a learned-position grid must
be square and the embedding width divisible into valid heads. The Qwen3 deepstack case proves both that a fifth
stacked block is rejected beyond the supported four and that a flagged block must exist in the encoder. All pass
1/1 with zero failures or errors after unique compiles of only `tests-vision_cases.adb`, each followed by bind and
link with compilation disabled. The unchanged production source, final test source and final isolated binary have
SHA-256
`9eb336ae73b3c4f14ede2ad53664de8f532981d3dae5619a67ce703091618771`,
`7370e9a4d74f8efac99b87505da6bf21bb4a0a003a1261a73aba065bebf9eb59` and
`adf652506c1c53c4f8c87cbbd0a0a1d9de056fefe16b631059f176e79916da91`. The Qwen2 raw counter and clean receipt
have SHA-256 `62267ef4885159bec1d2a47b98af7662f1845fbb0f69e9a475fbd468afe9babc` and
`166e04081f52bde0d38e28d49b8bc9e46c8cf31b251d4330e7384d0028e7ef52`; the shape raw counter and clean receipt
have SHA-256 `fe6155c39badfe2313d6f2cc21b587c45e5b017bfe2f65e571fe1baaf75d0d4d` and
`e239f0c28a366565b6d0bf6428e8ec01ddebc7d1429e01104a3d6255c34a5d1a`; the expanded deepstack raw counter and
clean cumulative receipt have SHA-256 `ec03b322a1c85dc1fcb98d46d47f4feab89bd0a31d2d0eea45961d22990e1dd2`
and `acb9efbcd03c4c2472c14fd6b0fe8f0011817608cd04fd6a860bb4b196b30963`. In final-union order these receipts add
five, eleven and seven distinct `Vision` lines, reducing its deferred gap from 436 to 413; the cumulative deepstack
receipt supersedes its earlier five-line version. The first out-of-range-block draft emitted only two flags and
therefore opened normally; its failed counter is excluded. All three clean receipts are queued for the single final
reconciliation; the published aggregate remains deferred.

The exact end-to-end workflow case now also proves `CLI.Work`'s next-step guidance for a completed task, a split
parent with candidate children, a parent resuming after one implementation child completes while another was
rejected, a dependency whose guidance changes from accepting the candidate to reconsidering it after rejection, a
task waiting through a split parent to that parent's first open child, and a task held by a candidate requirement.
An isolated second project also proves that `/work all`, when nothing is ready, names an accepted task's candidate
dependency and then identifies the same dependency as failed and retryable after its deliberate failure. It passes
1/1 with zero failures or errors after unique compiles of only `tests-cli_cases.adb`, each
followed by bind and link with compilation disabled; the instrumented production unit was unchanged. The production
source, final test source, isolated binary, raw counter and clean cumulative receipt have SHA-256
`c8124c4bbbc1efdf72f9c46775ac96e7bc570be1c9fc83b38f7f06ec94ab4a70`,
`89ba617e5cb090b229b64a5eb5d6f42212d609aa1719fb46da6325a6dddf3b17`,
`918cd7d3ec1b7459701a13551d9357733b228536b1566e01f79e91a727258d7c`,
`f34483046aae1a75722a6a797518dc6c8de3eb0acc20b5ac78f6cc09a16b99c7` and
`67a6f9ac5178c2d68439aae91d2fe5562eca7e16bd50fdd38ca8cf028213395c`. The cumulative receipt adds 54 distinct
`CLI.Work` lines beyond all preceding accepted evidence, reducing its deferred gap from 578 to 524 and superseding
the earlier 21- and 32-line receipts. Three drafts that used
manual completion, omitted the implementation child's changed file, or tried to cancel a candidate that the
contract requires rejecting are excluded; a reserved-word identifier was caught at compile time before any binary
or counter and is also excluded. The clean cumulative receipt is queued for the single final reconciliation; the
published aggregate remains deferred.

That exact workflow case now also creates an active copy workspace for a verification task and proves three
`CLI.Work` routes: `/work all` offers direct integration while the workspace is clean, `/work TASK-003` gives the
same integration next step, and `/work all` reports that the integration conflict recorded by a refused
`/task integrate` must be settled first. It passes 1/1 with zero failures or errors after a unique compile of only
`tests-cli_cases.adb`, followed by bind and link with compilation disabled. The unchanged production source,
final test source, isolated binary, raw owner counter and clean cumulative receipt have SHA-256
`c8124c4bbbc1efdf72f9c46775ac96e7bc570be1c9fc83b38f7f06ec94ab4a70`,
`0842d25a09ebef3d916bbe256c2a67129d5e07bd16be2e3eea981a7356c48f44`,
`075219eba191e09ff03a7c192c454a684889a2eba32d754434a271f27331cabe`,
`e615ece7d18217d1ee091125313a350bae16d728b34cbddeb75c1c8d99de59c5` and
`3637b2eaef2803044b54956ca44b1464c33717d545160e5472ee1d284e6281c9`. The receipt adds 11 distinct `CLI.Work`
lines beyond the preceding workflow receipt, reducing its deferred gap from 524 to 513 and superseding that root.
Three intermediate drafts established that conflict guidance follows a refused integration record rather than a
live diff; their failed counters are excluded. The clean cumulative receipt is queued for the single final
reconciliation; the published aggregate remains deferred.

That workflow case now also accepts an analysis task whose own permissions withhold source reading and proves
that `/work all` names the task and explains the withheld capability instead of offering it as runnable work. It
passes 1/1 with zero failures or errors after a unique compile of only `tests-cli_cases.adb`, followed by bind and
link with compilation disabled. The unchanged production source, final test source, isolated binary, raw owner
counter and clean cumulative receipt have SHA-256
`c8124c4bbbc1efdf72f9c46775ac96e7bc570be1c9fc83b38f7f06ec94ab4a70`,
`889d687e78082f7876c43b83a4ab1c6f499b36352b111bdad60616eabc65aca0`,
`89427e5e4eaf68aad4cb2495ed638e2c40ccc0f6f2dfa7b5f9c95efe43b0977f`,
`a7ebe2889856fba8f06ee29766c399da19e698a59e23374fc5441a2695f8903d` and
`72df11c5494680dd5bae8bf365bf840986a5933ef4498af340aa2469b7532a89`. It adds six distinct `CLI.Work` lines
beyond the preceding workflow receipt, reducing its deferred gap from 513 to 507 and superseding that root. The
clean cumulative receipt is queued for the single final reconciliation; the published aggregate remains deferred.

That workflow case now directly asks for work on the accepted task whose dependency failed and proves that the
next step retries the failed dependency; it also confirms the already-covered retry step for an explicitly blocked
task. It passes 1/1 with zero failures or errors after a unique compile of only `tests-cli_cases.adb`, followed by
bind and link with compilation disabled. The unchanged production source, final test source, isolated binary, raw
owner counter and clean cumulative receipt have SHA-256
`c8124c4bbbc1efdf72f9c46775ac96e7bc570be1c9fc83b38f7f06ec94ab4a70`,
`da98d7214b4facdf17c493924547a11d557f50e8d9bab3ef401df429883ebf9c`,
`1ac8ceff6d31dfd8badd45bfb117c20963819b8e09afddf75eca0e3a15147535`,
`7a6a6c1d77f0e9825a6649facd3fd1b28c75740add22cd0bea26701d6b376a73` and
`c93eda7d9819df0b230c7cd06809a123e43338d5a00daf1196082856f6519182`. It adds three distinct `CLI.Work` lines
beyond the preceding workflow receipt, reducing its deferred gap from 507 to 504 and superseding that root. The
clean cumulative receipt is queued for the single final reconciliation; the published aggregate remains deferred.

A new exact presentation contract now proves the public diagnostic-style predicate in both directions, renders a
catalog-backed note, reports embedding speed and placement, and reports every optional run statistic used for
drafting, repacking, panel reuse, context shifting and device placement, including hand-backs, split layers and
cache compaction. It passes 1/1 with zero failures or errors after warning-clean compiles of only
`tests-cli_cases.adb` and `untested_surface.adb`. The source-identical `Presentation` owner was then compiled alone
with the established coverage switches, the test binary was relinked without compilation, and the same exact case
passed against it. The production source, final test source, isolated binary, raw owner counter and clean receipt
have SHA-256 `66e894fb8cc2288aaaa024f9d74397793775213232cfd7d2ce50afa00664166d`,
`19c13d8fa99a9c5dbe23a1e1bcb8342665dbcea7cba20af7feab0736b6383d17`,
`0f4e24b7a8ded20fe039f7dc8b36871febd3e367c0e440d6c146bc1295b4b5b0`,
`e39444e56234483aab4aa6d5567ea3fd12a5377c1c8e8b2fbfba3c09b7aa581b` and
`bc011b01282f8118637b428028d3df650a488938adb323847406b3918aaf2073`. The receipt adds 41 distinct
`Presentation` lines beyond all preceding accepted evidence, reducing its deferred gap from 310 to 269.
`Styles_Diagnostics`, `Note_Line`, `Put_Statistics` and `Put_Embedding_Statistics` are removed from the explicit
untested-surface inventory, whose count falls from 76 to 72. Two compile-only drafts corrected the completion enum
name and a warning-as-error before any binary or counter was produced. The first passing replay used the still
uninstrumented owner and contributes no coverage; the final source-bound receipt supersedes it and is queued for
the single final reconciliation. The published aggregate remains deferred.

That exact presentation contract now also proves the human log-probability diagnostic and the JSON-lines file
reporter for two alternatives, including the unopened no-op, a missing-directory refusal, successful replacement,
and idempotent close. It passes 1/1 with zero failures or errors after recompiling only `tests-cli_cases.adb` and
relinking without compilation; the already source-bound instrumented `Presentation` owner was unchanged. The
production source, final test source, isolated binary, raw owner counter and clean cumulative receipt have SHA-256
`66e894fb8cc2288aaaa024f9d74397793775213232cfd7d2ce50afa00664166d`,
`aeebb9e058a37c6299e8766e9c6fca663165d93b1ab09db1da28fe6a2039fb64`,
`575928d5b2f51c60b98c13c43c6d707ead7461ebaa92c853402bd47ab103a96b`,
`83e351050391dec6d9ca15d80a4d86f076f04315557fc2db140fcbcb8c5759ee` and
`6a294cfb49524f309d452b08d4d874f3f553c7a2b207e0442529d0fc3d29b17d`. It adds 44 distinct `Presentation`
lines beyond the preceding statistics receipt, reducing its deferred gap from 269 to 225 and superseding that
root. The clean cumulative receipt is queued for the single final reconciliation; the published aggregate remains
deferred.

That exact presentation contract now also proves the public styled-command parser across known commands,
actions, arguments, punctuation, prose, paths, placeholders, unknown commands and already-styled text. It covers
styled diff lines, tone-classified pairs and whole-word marks, every JSON control escape plus invalid-byte repair,
and the generated-output sink's style, flush and closure-state contract off a terminal. The exact case passes 1/1
with zero failures or errors after a warning-clean compile of only `tests-cli_cases.adb` and a bind/link without
compilation. The unchanged and source-identical `Presentation` owner, final test source, isolated binary, raw owner
counter and cumulative receipt have SHA-256
`66e894fb8cc2288aaaa024f9d74397793775213232cfd7d2ce50afa00664166d`,
`1ac838697a1794fbf602486633e89a74d993a625882696e4dd9a9b24d39fa181`,
`8478b4b79757ed342502cec2a5f3fa6075f5d68ad1dc1bd7ddbc9221260b40d2`,
`e38364f21e59c9e2a47f80885b4f0c95450c22f835d0ecd6eb85a4f8a68dbbd7` and
`b77b6d8c2f94deba1e46f43da1edc1d6372f6bee29a93da68889279289c11e2c`. It adds 114 distinct
`Presentation` lines beyond the preceding log-probability receipt, reducing its deferred gap from 225 to 111 and
superseding that root. One compile-only draft contained a redundant exhaustive `others` choice and produced no
binary or counter; it is excluded. The cumulative receipt is queued for the single final reconciliation; the
published aggregate remains deferred.

The same exact presentation case now covers the remaining ordinary public branches for styled and structured
headings, fields, data rows, help, usage, marked asides, JSON literals, a non-JSON tool call, the failed agent
outcome, catalog-free descriptions and warnings. It passes 1/1 with zero failures or errors after a warning-clean
compile of only `tests-cli_cases.adb` and a bind/link without compilation. The unchanged and source-identical
`Presentation` owner, final test source, isolated binary, raw owner counter and cumulative receipt have SHA-256
`66e894fb8cc2288aaaa024f9d74397793775213232cfd7d2ce50afa00664166d`,
`c226d1a97311c476b7956726cd6eefa96e294e5bf2329900aa4c9772ececd5ff`,
`139529273166b6f3742493d5e5f7ee7c77734e24ea2d61bbf2af286bb4dcd4e7`,
`e16cfe20dfd3f62f9685b9adb08f91e6a68d5c267421c7b45f38ec64b8e7ac57` and
`31b6e20c2543b2baf2dda00083a3bf0244e1ba82102667e615005efe5a5eaea6`. It adds 32 distinct
`Presentation` lines beyond the preceding public-contract receipt, reducing its deferred gap from 111 to 79 and
superseding that root. The cumulative receipt is queued for the single final reconciliation; the published
aggregate remains deferred.

The existing exact Hub contract was replayed after compiling only the source-identical `Hub` owner with the
established coverage switches and relinking without compilation. It verifies listing parsing, quant and budget
selection, pinned and encoded URLs, proxy bypass rules, store identity, offline acquisition, exclusive fetch locks,
interrupted joins, revision changes and deterministic closed-proxy failures. The case passes 1/1 with zero failures
or errors; its proxy-connection and unresolved-model diagnostics are expected assertions. The production source,
unchanged test source, isolated binary, raw owner counter and receipt have SHA-256
`a6c9979f4d9304f776b160cc03c2912c16f5979a125d5c69855f96df3915f457`,
`c226d1a97311c476b7956726cd6eefa96e294e5bf2329900aa4c9772ececd5ff`,
`19643f8649437aaf902f79890f90a9f01f4fa56221921fb338c7e267b90e22d7`,
`cdaa974bd45afb8f074f1221ee9809be7b1c72f0a8d783dda89f327aceca2956` and
`65eef08a2bb5a3c3fdd417c73afd4053c7cf1ab3f15a152000393acd94df8961`. The receipt adds 44 distinct `Hub`
lines beyond all preceding accepted evidence, reducing its deferred gap from 286 to 242. It is queued for the
single final reconciliation; the published aggregate remains deferred.

A new exact Code Health engine contract now proves disabled initialization, explicit enable/disable state,
language-server binding, focused-test registration, validated fast and focused profile selection, invalid provider
rejection, a successful not-applicable baseline, no-op empty dispatch, synthetic current passing evidence and stale
evidence after the source moves. It passes 1/1 with zero failures or errors after a warning-clean compile of only
`tests-code_health_cases.adb`, a bind/link without compilation, and an isolated run against the separately
instrumented source-identical `Code_Health.Engine` owner. The production source, final test source, isolated binary,
raw owner counter and receipt have SHA-256
`e819dc75a549f0f8a2721bfb6750c21311e3402d9c1259a3fc74ae6478a895c2`,
`c480fffa7a8718d31fcd697e19afddbf3c930b30d88a089b0380da50c6760747`,
`2802f5dc5c77e2534ade754b9bfd87fd0930b7efafb50f891cb5a451cddd654e`,
`0e67eb2686f7331fc6fb6120a9370e6f3bfe90f5b011767a43ed2b93729d1091` and
`a4ecdf8bdd012564eac2020ede97b343a8149eb6ce6fbe07e31c7ef62b9f6fec`. The receipt adds 53 distinct engine
lines beyond all preceding accepted evidence, reducing its deferred gap from 134 to 81. One compile-only draft
lacked direct visibility of `Health_State` equality and produced no binary or counter. Exact replays of the existing
multi-provider and cache-reuse contracts passed but added no accepted line; all three non-contributing artifacts are
excluded. The new receipt is queued for the single final reconciliation; the published aggregate remains deferred.

The exact cache-reuse contract now also binds explicit changed-file and whole-project checks with dependency,
tool, timeout, cache and output policy; includes a removed Ada source and project-file dependency in the immutable
scope; and takes the accumulated fast result through a focused answer-boundary assessment. It proves that the
exact-input cache key distinguishes every policy field and input class, that focused scope includes the project
file, that a known warning regression remains classified across the level transition, and that its per-check warning
threshold blocks completion. It passes 1/1 with zero failures or errors after a warning-clean compile of only
`tests-code_health_cases.adb` and a bind/link without compilation. The unchanged and source-identical
`Code_Health.Engine` owner, final test source, isolated binary, raw owner counter and complementary receipt have
SHA-256 `e819dc75a549f0f8a2721bfb6750c21311e3402d9c1259a3fc74ae6478a895c2`,
`3571ad46de0d6c94703de0374e0bfed48120332101a3ac38dce5e821cdedcb65`,
`5743843d2463a3a744415b3d101ef25208d07b40ebdbcf1c99de2ffffbaa5191`,
`34f640fa29f68e44e587f317f90d01669aa9122bc62b9761cb7b9fa1283914b1` and
`be36666a9ea15e8d08323fd6f7d97155ff70dc5958b92b7570ac93005596da99`. It adds 33 distinct engine lines beyond
the control-plane receipt, reducing the deferred engine gap from 81 to 48. Both complementary engine receipts are
queued for the single final reconciliation; the published aggregate remains deferred.

A complementary source-stability contract now makes the fixture provider move the source tree while its analysis is
in flight and proves that the engine publishes the resulting operational check as explicit stale evidence rather
than a pass. The exact case passes 1/1 with zero failures or errors after compiling only
`tests-code_health_cases.adb` and rebinding/relinking without compiling the remaining suite. The unchanged and
source-identical `Code_Health.Engine` owner, final test source, isolated binary, raw owner counter and receipt have
SHA-256 `e819dc75a549f0f8a2721bfb6750c21311e3402d9c1259a3fc74ae6478a895c2`,
`f19813a7635ad20eb6a3db907e0e8a41819e3ab1bdd47926efd29811c02e2269`,
`3b69185ec2534dc4873100c17dbe4f0f845309ac2c09efc52a99e3ffd1b74432`,
`49978182997ce0f35fa0ef33f6ccc19358973db936e59253fbb56f6f3aa4d94c` and
`a441c9b8d2efd7a298588350e1960d26baf7aa7553a861de48139c4b8d2dbdcf`. The receipt adds 14 distinct engine
lines beyond the preceding complementary receipts, reducing the deferred engine gap from 48 to 34. It is queued
for the single final reconciliation; the published aggregate remains deferred.

The same source-stability contract now first proves that a provider-side source mutation invalidates baseline
capture with `Framework_Contract_Violation`, removes that mutation, and then captures the stable baseline used by
the assessment-race check. The corrected exact case passes 1/1 with zero failures or errors. The unchanged and
source-identical engine owner, final test source, isolated binary, raw owner counter and complementary receipt have
SHA-256 `e819dc75a549f0f8a2721bfb6750c21311e3402d9c1259a3fc74ae6478a895c2`,
`8959d6605b44746c65ec56ed4b2a88420c5bc20275a16690b0a6ca131da234d5`,
`46eb35dfcf8c2f5fe9b63459d9275c023b3d731c17f552af28565c35a953eb52`,
`1b0174bfe841d66675b941be053a743a7e0a7d28ba4af484a34b1738b30917c4` and
`0f7aec842c0ab53f02a557d33bbc5b5e41a88aa3bfae398ce67f448ab625efd6`. The receipt adds the two baseline-integrity
lines beyond the preceding receipts, reducing the deferred engine gap from 34 to 32. An earlier extension reused
an already-present fixture file, so its second mutation was byte-identical; that failing run is excluded. The
corrected receipt is queued for the single final reconciliation; the published aggregate remains deferred.

The exact cache-reuse contract now also makes the provider's cache probe report a different toolchain fingerprint
from the subsequently analyzed result and proves across two dispatches that the disagreement cannot create reusable
evidence. It passes 1/1 with zero failures or errors. The unchanged and source-identical engine owner, final test
source, isolated binary, raw owner counter and complementary receipt have SHA-256
`e819dc75a549f0f8a2721bfb6750c21311e3402d9c1259a3fc74ae6478a895c2`,
`fd561008199cafdbd6dce3be75a11cfff47475b62c38ef095885d55d57d42658`,
`a8910e1def82d4ff232b4d6711359ed429beee1593e5383da339ddee68fa0fb7`,
`254e1d221a081efd15ef9d6be2590deff97aab1a92a2866df53611fbff2ca887` and
`88fb4740385ec7f8e4b3ecd46228958f24b296f4484c60a00c2ad6c25fa0cabb`. The receipt adds the cache-invalidation line
beyond the preceding receipts, reducing the deferred engine gap from 32 to 31. It is queued for the single final
reconciliation; the published aggregate remains deferred.

The fast and focused cache-contract fixtures now use distinct blocking thresholds for the same warning: fast
publishes it as a non-blocking warning, while focused lowers the threshold and blocks it at the answer boundary.
The exact case passes 1/1 with zero failures or errors. The unchanged and source-identical engine owner, final test
source, isolated binary, raw owner counter and complementary receipt have SHA-256
`e819dc75a549f0f8a2721bfb6750c21311e3402d9c1259a3fc74ae6478a895c2`,
`206e673d4ea42809adafa5373293a474d49ceebabc781c98f544cccde9499291`,
`4161cb84b2f4e54bb71f03f477e9d0e7901b5e2bc7b719ec51ffb75fcb960d7b`,
`ac43dd686e8d01ddec35598691591b3e52defdd5224698fe266ab574accfa318` and
`bb66b124a2c7cbcd6fb7aa815760a5e78307b2d892ac13ddae4c637bbe5c60a4`. The receipt adds the non-blocking warning
line beyond the preceding receipts, reducing the deferred engine gap from 31 to 30. It is queued for the single
final reconciliation; the published aggregate remains deferred.

A new exact refinement contract now runs a new error through fast analysis and immediate focused analysis, proving
that the same fingerprint remains a blocking regression, then presents a different focused-only fingerprint and
proves that it remains conservatively blocked rather than being treated as known fast evidence. It passes 1/1 with
zero failures or errors after compiling only `tests-code_health_cases.adb` and rebinding/relinking without compiling
the remaining suite. The unchanged and source-identical engine owner, final test source, isolated binary, raw owner
counter and complementary receipt have SHA-256
`e819dc75a549f0f8a2721bfb6750c21311e3402d9c1259a3fc74ae6478a895c2`,
`60f328c273be5db0bb4fa39d28a365a2ad9423285eb377b908f9a1c0aa34da41`,
`66fcaab35046fcdea65f0ab27a7a36cfd47ed512aca499ac966c1545fe45e948`,
`c34f5c18fc32b362133140493ce2b609d88eeb856ddec580677d6940c8bbfd8b` and
`bb60d4dc5a716c7687e9214c3032930a7ff456a80f0931a51ab8fc76ecd65be6`. The receipt adds six distinct focused
refinement lines beyond the preceding receipts, reducing the deferred engine gap from 30 to 24. An intermediate
passing receipt that exercised only the matching fingerprint is excluded in favour of this completed contract. The
completed receipt is queued for the single final reconciliation; the published aggregate remains deferred.

A new exact provider-failure contract now proves both engine boundaries: an explicit provider error with no
structured check aborts dispatch and remains unavailable when retried at the answer boundary, while a provider
exception is contained as a required failed check and published as explicit unavailable evidence. It passes 1/1
with zero failures or errors after compiling only `tests-code_health_cases.adb` and rebinding/relinking without
compiling the remaining suite. The unchanged and source-identical engine owner, final test source, isolated binary,
raw owner counter and complementary receipt have SHA-256
`e819dc75a549f0f8a2721bfb6750c21311e3402d9c1259a3fc74ae6478a895c2`,
`bce3e32b9b3e04fb618e313f941ee1e513e5c4360200693357e975618e88d819`,
`ce3046bf6db513e09b4a632995e167bd64d71d6578e4fc6401727b43b3dcbc9a`,
`564976dd0eced032db4647d0a78d15ef09593c298acb8dd67c7b8b55ca8f66bb` and
`90eed83d57bd478e8ca9ba02210027e8e9b5f2897cbe609e29875e7910fa9478`. The receipt adds four distinct provider-
failure propagation lines beyond the preceding receipts, reducing the deferred engine gap from 24 to 20. It is
queued for the single final reconciliation; the published aggregate remains deferred.

The provider-failure contract now also captures a valid baseline with the repair provider, changes the source
without an earlier fast dispatch, and makes the provider return an explicit no-check failure when the answer-boundary
assessment discovers that change. It proves that the boundary returns unavailable instead of hiding the provider
error. The corrected exact case passes 1/1 with zero failures or errors. The unchanged and source-identical engine
owner, final test source, isolated binary, raw owner counter and complementary receipt have SHA-256
`e819dc75a549f0f8a2721bfb6750c21311e3402d9c1259a3fc74ae6478a895c2`,
`dac7a5364dc2b509c177dd29e1a07d0dbdf431deda394e07f6d66cacb0ffede1`,
`6de86616b59652dd4fdd018e81e4b05da9c1844ca0a20da48bebcd7c7e239c96`,
`77d284ae19d6294ae1f7178cf0cc163cdb175a4d5ea8d57acf3e8fe23cba8c92` and
`ebdb0ce5a20c3fb2a5b050bdfcaf31dcc63357ba8dae5dee08416cd33eac21de`. The receipt adds two distinct
answer-boundary propagation lines beyond the preceding receipts, reducing the deferred engine gap from 20 to 18.
An earlier extension omitted baseline capture and therefore could not exercise this boundary; that failing run is
excluded. The corrected receipt is queued for the single final reconciliation; the published aggregate remains
deferred.

A new exact return-to-baseline contract now captures a clean baseline, publishes focused blocking evidence for a
changed tree, restores the source byte-for-byte, and proves that the next answer-boundary assessment publishes a
current pass for the restored snapshot instead of retaining evidence for the changed tree. It passes 1/1 with zero
failures or errors after compiling only `tests-code_health_cases.adb` and rebinding/relinking without compiling the
remaining suite. The unchanged and source-identical engine owner, final test source, isolated binary, raw owner
counter and complementary receipt have SHA-256
`e819dc75a549f0f8a2721bfb6750c21311e3402d9c1259a3fc74ae6478a895c2`,
`f015a967ae21e1f4c7fa3e72696678c66a9a935d749a7e2bb95ff021dc4094ac`,
`543ec11ef64fe2f7cde4bb8aa5edd3517ee6ae60b2768960d7b8a386df72f80d`,
`dddc776e3abc3c62ca2a60d627f6dbd051d0d72f0e97c9615a8ebe0673530ac9` and
`e07fdd62459a1325286d732bec747c08b45beec413831e9f350425935ee44f0e`. The receipt adds the restored-snapshot
comparison line beyond the preceding receipts, reducing the deferred engine gap from 18 to 17. It is queued for
the single final reconciliation; the published aggregate remains deferred.

The exact store/cache contract now also makes its provider mutate the source tree while a store-backed analysis is
running. It proves that the snapshot and framework guards detect the movement and that the store refuses the
resulting invalid assessment transaction with `Framework_Input_Invalid` before publishing feedback. The corrected
case passes 1/1 with zero failures or errors. The unchanged and source-identical engine owner, final test source,
isolated binary, raw owner counter and complementary receipt have SHA-256
`e819dc75a549f0f8a2721bfb6750c21311e3402d9c1259a3fc74ae6478a895c2`,
`480ea582de627c379d981d14064f87d813032e760c83c95f8e81f70064b6306c`,
`7daf481db0c33f317a4ada6134b13c742504a9cbefe9218c4dabfbecf6dd8318`,
`1bc5ae8fbfe83a0c5f105d1180d8e1b6f07634537248112baf9762c26bfc1dc7` and
`a643ffbb549f072fb84e4c09b642f8ec888626bbbec09a9564ce0e1c8a503d87`. The receipt adds the framework-guard stale
line beyond the preceding receipts, reducing the deferred engine gap from 17 to 16. Two exploratory runs expected
the no-store stale presentation rather than the stricter store refusal and are excluded. The corrected receipt is
queued for the single final reconciliation; the published aggregate remains deferred.

The existing exact end-to-end workflow contract was replayed after refreshing only the source-identical
`CLI.Intents` owner with one `-gnatA` and the established coverage switches, then relinking without compilation. It
passes 1/1 with zero failures or errors. The production source, unchanged test source, isolated binary, raw owner
counter and receipt have SHA-256 `8e770621d4f21b8714d6be00be25b1a65232813ec94ef1f3c0a281ab13f06a10`,
`c226d1a97311c476b7956726cd6eefa96e294e5bf2329900aa4c9772ececd5ff`,
`451e11c015a2bdc34be718f471854d536f3fcefd618c4e1aedf291114ae48897`,
`d854a7e76419172d4f8a5f7ffbf1a496724fe58c9c67d5665f23f0f849cb908d` and
`0af767c9351f93b2c7ffd2adaa877e321c03e744299d2998ad92ed43057bdcc9`. The receipt adds one distinct `CLI.Intents`
line beyond all preceding accepted evidence, reducing its deferred gap from 450 to 449. A replay of the existing
program-facing project-command contract added no distinct `CLI.Intents` line and is excluded. The contributing
receipt is queued for the single final reconciliation; the published aggregate remains deferred.

The exact program-facing project-command contract now also revises a document-labelled requirement from its
original provenance after the document changes, proves that the derived task is retitled with it, then removes the
label from the document and proves that a second `from-document` revision is refused. It passes 1/1 with zero
failures or errors after compiling only `tests-cli_cases.adb` and rebinding/relinking without compiling the remaining
suite. The unchanged and source-identical `CLI.Intents` owner, final test source, isolated binary, raw owner counter
and receipt have SHA-256 `8e770621d4f21b8714d6be00be25b1a65232813ec94ef1f3c0a281ab13f06a10`,
`657650672b5d117dead4011a918fb964e825a686b0fc1d55fdd725a2347c7455`,
`0f09b517c790ab4588304d6a6bfb1e657ca8f4579efd743e2660663648ff1d40`,
`572a52a417e2d05cb1c4eb8da75311411e2c8e9b60bd9e7458e5d49ee437205b` and
`bf1ccb06040ced40b187beab787e0ee6a0434a7f52bf68dec206b6b6aa08a211`. The receipt adds 11 distinct
`CLI.Intents` lines beyond the preceding workflow receipt, reducing its deferred gap from 449 to 438. Two drafts
looked for the refusal text in the shell helper's stdout while the human-form error correctly went to stderr; their
failed counters are excluded. The finalized receipt is queued for the single final reconciliation; the published
aggregate remains deferred.

The same exact program-facing project-command contract now also proves both remaining document-revision lifecycle
edges: revising an already-current labelled requirement succeeds without inventing a change, while revising the
same requirement after retirement is refused. It passes 1/1 with zero failures or errors after compiling only
`tests-cli_cases.adb` with the locked Alire toolchain and rebinding/relinking the existing isolated suite. The
source-identical `CLI.Intents` owner, final test source, isolated binary, raw owner counter and receipt have SHA-256
`8e770621d4f21b8714d6be00be25b1a65232813ec94ef1f3c0a281ab13f06a10`,
`4190463c79f1c538797aa5b76eba61422065c059cdc877cb3a6c6a12ae47596d`,
`25ed06f434274b81b0d16db015784344cc2524b650f04118c90f6c8ad7dc144c`,
`d8fd269e73b92ba52b1a13297e27edb45474414b51fdb5a3cc88cf6d94d99f1a` and
`c8ffd0d4000aecdd3e51f4461a35b413e7cf5a8c9cd4c4dd66241cf17d05acf7`. The receipt adds two distinct
`CLI.Intents` lines beyond all preceding accepted evidence, reducing its deferred gap from 438 to 436. An initial
host-toolchain bind was rejected before execution; it produced no test result or coverage counter and is excluded.
The passing receipt is queued for the single final reconciliation; the published aggregate remains deferred.

That exact contract now also proves four source-boundary refusals: a document that explicitly marks its labelled
requirement obsolete, a source document that has disappeared, a source path that is a directory rather than a file,
and a handmade requirement with no document provenance. It passes 1/1 with zero failures or errors after another
single-unit compile and bind/link. The unchanged `CLI.Intents` owner, final test source, isolated binary, raw owner
counter and receipt have SHA-256
`8e770621d4f21b8714d6be00be25b1a65232813ec94ef1f3c0a281ab13f06a10`,
`4be4c88ee518098014ffdfa581d9cd80459a3f486e8f9d2f7f092ed73d3dc612`,
`de7477085d982d817637fbd5da8c98d1d0edf9b60d6b93211018e799eba0c7f6`,
`5c1973ac596c60cffc82430e1eafb8984e566b62dfa4dd5d93df74b10b84e322` and
`8f051f9de9c9afd4fe992b7de9367ab6d22c921900370c6ec46a6a6fd6dd3a76`. The receipt adds 16 distinct
`CLI.Intents` lines beyond all preceding accepted evidence, reducing its deferred gap from 436 to 420. The passing
receipt is queued for the single final reconciliation; the published aggregate remains deferred.

The final program-facing contract additionally proves that an accepted requirement may supersede another accepted
requirement while each already-derived task remains attached to the requirement it was created to serve. The exact
case passes 1/1 with zero failures or errors. The unchanged `CLI.Intents` owner, final test source, isolated binary,
raw owner counter and receipt have SHA-256
`8e770621d4f21b8714d6be00be25b1a65232813ec94ef1f3c0a281ab13f06a10`,
`4b1ba46ccac3abb1da5742cf0971e18dc30d99960d15edf4a5a39c78bd2af77f`,
`319e993c4325b88fe3d9127b0b5149a169213ba6e2a453326624849fd0f3fa8c`,
`121e047cadccca1a8129bf3a748520719c43ebf4bfea048b5464be95872c5a00` and
`dcf0e444e740387739b97b4f8432a611be46b82cb496a8fe9b4588949407595d`. Its `CLI.Intents` and
`CLI.Project_Commands` receipts add no distinct line beyond preceding accepted evidence and are excluded from the
coverage union. Five exploratory drafts assumed an accepted replacement was already final or tried to bypass the
mandatory task and Code Health transitions; their failed counters are excluded.

The finalized supersession contract also refuses a missing original, a missing replacement, self-replacement and an
already-retired replacement. The exact case passes 1/1 with zero failures or errors. The unchanged `CLI.Intents`
owner, final test source, isolated binary, raw owner counter and receipt have SHA-256
`8e770621d4f21b8714d6be00be25b1a65232813ec94ef1f3c0a281ab13f06a10`,
`bf2763343de3cf9eb4079f1767cc91ecbd3120c50ed004bd734a2a78a801aabe`,
`7ca172f70ba423f16f6798390b18383bd22946df6506ddd8d87952b3d37a2926`,
`4edc45662d136c629289c2fbec742090fc9e7fd8a47046507a0a250aac6ec760` and
`63f3c82e5e9cdd5e8223157cab2551786e883605007e3f4fd11d6c20c5bd4dd2`. It adds two distinct
`CLI.Intents` lines, reducing its deferred gap from 420 to 418, and is queued for final reconciliation.

The source-identical Qwen-Image decoder was instrumented alone and its exact CPU and device reference cases each
pass 1/1. Their union adds one distinct decoder line; the device receipt adds nothing further and is excluded. The
owner, unchanged image test source, isolated binary, CPU raw counter and CPU receipt have SHA-256
`a122b766c1add72398fed3b565f380943c71d7293ccb49263f76f7b07760d986`,
`4b2c6ddfc08f76c0116863a6ca1687523ba5afda4c3704044d5d39be4628744f`,
`426221f03a86007751d59b6edb99c33eaf678fd0959d3246cf7bc667bccbccd3`,
`8b240278e309a3e5e0f0194c80b3d4ffe9d13c0d15b02231d2fc8f82feb82bae` and
`ff697b0c525952b9ca9491b6cbcde8a6c098462e06961d9ff551ca0a9e76e735`.

Two exact tests against the separately instrumented, source-identical Qwen-Image owner pass 1/1: malformed denoiser
shapes are refused and damaged panel-cache entries are rebuilt. They add one and four distinct lines. The owner,
unchanged image test source and final isolated binary have SHA-256
`1606a2fae455e6938146dcc47e93e815896491456c2a6cae5e6d2d54f75be39e`,
`4b2c6ddfc08f76c0116863a6ca1687523ba5afda4c3704044d5d39be4628744f` and
`642a38df6477f42429d93510e97eabbe09bd802f087181fac35dd36e71582a14`. Shape raw/receipt hashes are
`6193acc5bf5056ff2454d553108575cf1293c42208c916c18e735322813ecd47` and
`19d2328776856509e2266488f2710943f5a3eca2bc69617371f2ecde968aeab8`; panel raw/receipt hashes are
`65cf34955c868b94622ca24bacad6475403ac8e3b4af2a1709dd9a523b1618ed` and
`b301e4b48384a0204eaeb4e5a0cfde6ec576253583d4d2e0307734a03708670c`.

The passing exact end-to-end workflow counter was also extracted for its source-identical `Framework.Work` owner.
It contributes seven `Execute_Work` lines and three `Plan_For` lines not present in any accepted receipt, while the
same run's Verification and Bootstrap owner receipts add no distinct line and are excluded. The main owner,
`Plan_For`, `Execute_Work`, unchanged test source, isolated binary, raw owner counter and receipt have SHA-256
`c738dcc27d2c3daa33542dce010704e7d98e43933a3c4b5753900bb22dd650c4`,
`fb0cc88a09e4df212cd6d8dad8093937e663b6f9b89b891923599976fa6e4c0c`,
`9fa1b4d6da4433e812f1117f2c0f1f813d2c9d09655dc42698c1d2466a5c6930`,
`c226d1a97311c476b7956726cd6eefa96e294e5bf2329900aa4c9772ececd5ff`,
`451e11c015a2bdc34be718f471854d536f3fcefd618c4e1aedf291114ae48897`,
`67ea64b3751ae1cd67f10f4cca2e9c9858e92360c95c0e23cddf4089f6cedf90` and
`cf325c19b2bdc81df48147cd88a012ef5410fec29f283442a6fffa486a45d40c`. The receipt reduces the deferred
`Execute_Work` gap from 222 to 215 and `Plan_For` from four to one. It is queued for the single final reconciliation;
the published aggregate remains deferred.

The exact program-facing project-command case now also imports a labelled requirement and proves that a
document-owned identifier such as `FR-001` resolves through provenance wherever the generated requirement
identifier is accepted. It passes 1/1 with zero failures or errors after a unique compile of only
`tests-cli_cases.adb`, followed by bind and link with compilation disabled; the instrumented
`CLI.Project_Commands` production unit was unchanged. The production source, final test source, isolated binary,
raw counter and clean receipt have SHA-256
`896bf499e01d328f7c29d2499274eb89169f4bb6a877bd6267b9693bb9a4d9cd`,
`58cc99482894c68e11ac64a7ee5be3b341c50a4d12de733f4469a3f37d3e5f89`,
`741333eaab97912db0cfa584e2bc3b71385162dacd809a8978bc1f2643298dd1`,
`663fb2798637016f92b59218d5deae31395206709847e8157cc96dc87115ab87` and
`e2e542769bd27351dae169147cf8e3b56c2c48f61d3edf13426ee10a6eef1008`. The receipt adds eight distinct
`CLI.Project_Commands` lines beyond all preceding accepted evidence, reducing its deferred gap from 565 to 557.
The unmodified baseline replay passed but added no accepted line and is excluded. The clean receipt is queued for
the single final reconciliation; the published aggregate remains deferred.

The same exact program-facing case now accepts the labelled requirement, asks the shared requirement check to
verify it without evidence, and retires it while naming the still-open derived task. It again passes 1/1 with zero
failures or errors after unique compiles of only `tests-cli_cases.adb`, each followed by bind and link with
compilation disabled. The unchanged check-route source, final test source, isolated binary, raw project-command
owner counter and clean cumulative receipt have SHA-256
`5638d36548259d97d3d539ea285a918d0d8f1521ef888559ab0f5487b777a7f6`,
`9927c708d433bc2fdcae7095edf97a4916ba050a1bcfc6218cba13442f939424`,
`1201a7277c2c529197aba6a9e0ccf162da4f1beb64670526109a92bfba56347d`,
`482a7468638c117386eea685c5008ad0117c9b0ff6b256164eaff8caf3cb0c03` and
`9eebd084532a6a96979728d204f4daf9a54bde561da335022330e1879e3a8d99`. Beyond the earlier eight main-unit lines,
the cumulative receipt adds one `CLI.Project_Commands.Run_Line.Check` line. The first retirement draft correctly
refused moving a candidate directly to obsolete; its failed counter is excluded. An `CLI.Intents` extraction from
the passing run adds no accepted line and is excluded. This cumulative root supersedes the label-only root in the
final queue; the published aggregate remains deferred.

The exact grammar-constrained run case now also exercises JSON-schema and grammar-file constraints through the
full command pipeline. It proves inline and file schemas are converted and compiled before the tiny vocabulary
cleanly reports that no token can satisfy them, malformed schema text and missing schema files are refused, a
valid grammar file constrains generation, and malformed or missing grammar files are refused before generation.
It passes 1/1 with zero failures or errors after unique compiles of only `tests-cli_cases.adb`, each followed by
bind and link with compilation disabled; the instrumented run pipeline was unchanged. The production subunit,
final test source, isolated binary, raw owner counter and clean cumulative receipt have SHA-256
`c30bdbf169879820d22c782d0863c47f3c2c47177d5771faad96e3f6eda8d09a`,
`fe9c3b0bf9bc4b8feb3afab755cf81b64d35c4b58a49456c85c1a195b78ffa44`,
`6471d0efe27e31f73f94155dadf2a6596856c39d81420576f3a743fbe52d9963`,
`28f4abbfdbbd17325414302e2969aeb4e7b0b64aaaa057b2829e9f6d3dd9596c` and
`b25fc7b44c336a885e44692674dd43a22776c6b2903e480c7dcee5b6ae2374f3`. The cumulative receipt adds 27 distinct
`CLI.Execute.Run_Command.Do_Run.Run_With` lines beyond all preceding accepted evidence, reducing its deferred gap
from 527 to 500 and superseding the earlier 19-line schema-only receipt. Existing exact grammar, tools and saved-
session replays passed but added no line and are excluded. The first grammar-file draft used an empty production,
which is valid grammar; its failed assertion and counter are excluded. The clean receipt is queued for the single
final reconciliation; the published aggregate remains deferred.

The exact tool-template case now also exercises `--tools-file`: valid JSON definitions reach the model-template
compatibility check, malformed definitions are refused by the tools reader, and a missing file is refused by the
I/O boundary before generation. It passes 1/1 with zero failures or errors after a unique compile of only
`tests-cli_cases.adb`, followed by bind and link with compilation disabled; the instrumented run pipeline was
unchanged. The production subunit, final test source, isolated binary, raw owner counter and clean receipt have
SHA-256 `c30bdbf169879820d22c782d0863c47f3c2c47177d5771faad96e3f6eda8d09a`,
`15b2f9213b115fe9e1b33a39be27bbf69fb306b8305d040d891b1e0c4d5814aa`,
`5b55f35ca9b315a9e583ca2d7e90de388cba637c492dbac00ca4249f84e2a1c0`,
`fcb6dc00dcb23afee1611dd0456a9dc1202e52eea5aacb3d5414c807d602d685` and
`21441a4b752fb5a8ce2da5e40a007990c45961bbfd139c299f141fd2c00fb842`. The receipt adds seven distinct
`CLI.Execute.Run_Command.Do_Run.Run_With` lines beyond all preceding accepted evidence, reducing its deferred gap
from 500 to 493. It is queued beside the constraint receipt for the single final reconciliation; the published
aggregate remains deferred.

A new exact LoRA CLI case now proves that a valid scaled adapter is attached in runtime mode and that the run
pipeline cleanly refuses merge mode combined with bf16 repacking, a missing adapter, a malformed container, and a
valid GGUF whose metadata says it is not an adapter. It passes 1/1 with zero failures or errors after unique
compiles of only `tests-cli_cases.adb`, each followed by bind and link with compilation disabled; the instrumented
run pipeline was unchanged. The production subunit, final test source, isolated binary, raw owner counter and clean
receipt have SHA-256 `c30bdbf169879820d22c782d0863c47f3c2c47177d5771faad96e3f6eda8d09a`,
`684890d7146a81b53601fb034859c1394023e1a1dc01188547ef4b8e9bdde844`,
`10f71c44dacd55b98d3b5e25adddba45a21f8034a4d54fa45adac4f4c51a97c6`,
`322a093d30b05b1201d73151e32d33c684c0219c141e836e09176e1eeb758121` and
`9ff108a0553168b1160e7cd074a3cc0012ecc563f806384bef90fee4787b6b3d`. The receipt adds 28 distinct
`CLI.Execute.Run_Command.Do_Run.Run_With` lines beyond all preceding accepted evidence, reducing its deferred gap
from 493 to 465. A valid merge-mode run exposed an internal `STORAGE_ERROR`; removing the host stack limit did not
change it, so both failed counters are excluded and the production defect remains explicit for remediation. The
clean runtime receipt is queued for the single final reconciliation; the published aggregate remains deferred.

A second new exact run-pipeline case now proves that `run` refuses a bidirectional encoder with no output head,
reports that a requested draft-token count changes nothing when no draft mechanism exists, refuses an explicitly
missing draft model, and refuses high reasoning effort when the model's template carries no reasoning control. It
passes 1/1 with zero failures or errors after a unique compile of only `tests-cli_cases.adb`, followed by bind and
link with compilation disabled; the instrumented run pipeline was unchanged. The production subunit, final test
source, isolated binary, raw owner counter and clean receipt have SHA-256
`c30bdbf169879820d22c782d0863c47f3c2c47177d5771faad96e3f6eda8d09a`,
`4f0492965c19cf78612f8912ff495340d6ac504711a8f62cf20d8a7d61c94e41`,
`89d7c36ef1ebff70a6b49d2b69826b2e0511fc6b95dabdb5b7e18ebf2ec93f2b`,
`30892da3ab008b4357fda0f6298036d4188347fcb2b1a95bfbd57368ced125fb` and
`150b18b5e8f2b5a72989c8ffb4906605c67047e688367030f6212c799aee08fc`. The receipt adds 22 distinct
`CLI.Execute.Run_Command.Do_Run.Run_With` lines beyond all preceding accepted evidence, reducing its deferred gap
from 465 to 443. It is queued beside the other run-pipeline receipts for the single final reconciliation; the
published aggregate remains deferred.

That exact run-validation case now also proves the runtime refusals for `--raw` with `--agent`, a stop token past
the model's vocabulary, and a directory named as the log-probability output, while a valid logit bias is applied
without changing a zero-token run into a failure. It passes 1/1 with zero failures or errors after a unique compile
of only `tests-cli_cases.adb`, followed by bind and link with compilation disabled. The unchanged production
subunit, final test source, isolated binary, raw owner counter and clean cumulative receipt have SHA-256
`c30bdbf169879820d22c782d0863c47f3c2c47177d5771faad96e3f6eda8d09a`,
`fa131f452f2c41d06f0cf618e70c9ed19e5eee4e0e13afb4e7531b9f19275b93`,
`800ba91ac38ed2007db15f25e6bdab62945c7039c706ebbe37e24cfe4e255580`,
`787ae8b6b2e33d57bd0bf17bb71ec74008abbb21fa9458e18d99480b2b1ac246` and
`9d6bcf1ed8da3978ef9712c04a38baba7e1e982715248fb22e144b4535ecb389`. The cumulative receipt adds 26 lines
beyond its preceding 22-line receipt, reducing the deferred `CLI.Execute.Run_Command.Do_Run.Run_With` gap from
443 to 417 and superseding that earlier root. A tool-aware top-level agent expansion passed after its fixture was
given enough context but added no accepted line, so both its short-context failed counter and passing receipt are
excluded. The cumulative validation receipt is queued for the single final reconciliation; the published
aggregate remains deferred.

A final-registered exact CLI case now starts below an initialized project, proves that `Recover_Here` discovers
and opens the project above, moves the process to its top, and preserves `sub/dir` as `Started_Below`, then restores
the test process's original directory. Its expanded fixture also proves that the opening summary counts three
ready tasks, reports no candidate work, omits a split parent whose parts remain open from the set-aside list, and
names the one genuinely blocked task. It passes 1/1 with zero failures or errors after a unique compile of only
`tests-cli_cases.adb`, followed by bind and link with compilation disabled; the instrumented production unit was
unchanged. The production source, final test source, isolated binary, raw counter and clean cumulative receipt
have SHA-256 `896bf499e01d328f7c29d2499274eb89169f4bb6a877bd6267b9693bb9a4d9cd`,
`1434837e813b61faa508c25f2c3a820b027699155dc147f12252e0224e5c872f`,
`07721b4e5aabbf981fd2ca0a488ae935fb0da6f45ee9062b597c5f383777e2bb`,
`0ccaf044df84be09f2cc833c390ecc826c2acfdc4b43211c3df3db88a0c6bdfa` and
`dcb750bc94669fa9791cd23a76b7893b2472a1be90542722a3aad8704072e7ef`. The cumulative receipt adds 13 distinct
`CLI.Project_Commands` lines beyond all preceding accepted evidence, reducing its deferred main-unit gap from 548
to 535 and superseding the earlier nine-line root. `Recover_Here` and `Started_Below` remain removed from the
explicit untested-surface inventory, whose count is 76. The first fixture draft correctly stopped at the
noninteractive confirmation safeguard. Four later assertion-only drafts exposed the split children as ready and
the summary as diagnostic-stream output; their failed counters are excluded. The clean cumulative receipt is
queued for the single final reconciliation; the published aggregate remains deferred.

That recovery case now also creates one task in verification with an active copy workspace and proves that the
opening summary names exactly one item waiting to be taken in and gives `/task integrate TASK-006` as its action.
It passes 1/1 with zero failures or errors after a unique compile of only `tests-cli_cases.adb`, followed by bind
and link with compilation disabled. The unchanged production source, final test source, isolated binary, raw
owner counter and clean cumulative receipt have SHA-256
`896bf499e01d328f7c29d2499274eb89169f4bb6a877bd6267b9693bb9a4d9cd`,
`ff6e382ec1a15790175fc40c57acd79a036c054b4b960fde03a25c46a7d6a2f6`,
`ae136e8e22fa8c713f9f2b6423664f80a7484d2b58436f1a5be3fc99151a2af7`,
`c1af33ce8b94daacbe3bb3763a5dbe00c5e41cae958bdc8190d57c8dd9600c5d` and
`98008bf8b27cb1348a0ab3b6a662af93322dfdd214c185339b55e20e2d95a051`. It adds seven more distinct
`CLI.Project_Commands` lines beyond the preceding recovery receipt, reducing the deferred main-unit gap from 535
to 528 and superseding that root. The cumulative receipt is queued for the single final reconciliation; the
published aggregate remains deferred.

The same recovery case now leaves one additional task running without a live agent, proves that opening reports
the repair and includes the task in the blocked summary, then holds the store from a first session and proves that
a second opening falls back to a read-only view with the lock guidance. It passes 1/1 with zero failures or errors
after a unique compile of only `tests-cli_cases.adb`, followed by bind and link with compilation disabled. The
unchanged production source, final test source, isolated binary, raw owner counter and clean cumulative receipt
have SHA-256 `896bf499e01d328f7c29d2499274eb89169f4bb6a877bd6267b9693bb9a4d9cd`,
`d4bc218b50b1ebe5d768c06d60ca3ffebdb57d4583ebbc2b5511cdf4f65ac990`,
`85c4d4204d7d61958c7efc2e94e6b3d7b16c7dc48409cabead9ea3fb6d322fea`,
`a4a1a2a2ee0f279c2052df9c4687e9014139910f7305813be28b07ea09a52e1c` and
`8fb02a113b3a52c31d097731ec49ac3ef6b54cae9bab7abbbc41b4579047d943`. It adds five more distinct
`CLI.Project_Commands` lines beyond the preceding recovery receipt, reducing the deferred main-unit gap from 528
to 523 and superseding that root. The cumulative receipt is queued for the single final reconciliation; the
published aggregate remains deferred.

The exact template-expression case was replayed after instrumenting its owning `model_runner-templates.adb`
compilation unit, the valid GNAT route for the separate renderer body. It passes 1/1 with zero failures or errors
and adds five lines beyond preceding accepted evidence: two in `Templates.Render`, one in
`Templates.Render.Each_Begin`, and two in `Templates.Compile.Compile_Statement`. The unchanged owner source,
renderer source, unchanged template test source, isolated binary, raw counter and clean receipt have SHA-256
`c3d323e06d3141fe770499793786d9be5d870009bc3562c058473e8a43aa7514`,
`cfb3381b3a70448c374fb7f88e1bd89c6db87912299b5a42773ca73db9719c13`,
`c6b7f9f3c560cd899b9ff68ada53eea9639b469ab51ed3f2026afbfefdf3f745`,
`9476a93f90bd911000ddb481d3ee005a5de88a709c78741c09bb88edddb64999`,
`09a598bee3016b7631e0832a5077b616d5b1991120e9e11d6c0dd77626b0c951` and
`e7fad8f54dbe08e96fc10a5ff050e382755d17dd764608aab6d27fda504ed17e`. The direct subunit build was correctly
refused by GNAT before producing an executable or counter and is excluded. The clean receipt is queued for the
single final reconciliation. A later exact expansion covering additional value predicates, descending ranges,
text length and delimiter-free split refusal passes 1/1 but adds no previously uncovered emitted line; that receipt
is excluded. The published aggregate remains deferred.

The same exact initialization lifecycle case now also proves the preflight diagnostics for an npm project whose
manifest names no test script, a tests directory omitted by the configured check, an unavailable check executable,
a shell check refused by execution policy, and a retained Alire manifest whose crate name differs from the files
the template writes beside it. It passes 1/1 with zero failures or errors after rebuilding only
`tests-cli_cases.adb` and relinking the isolated binary. The unchanged `CLI.Init` source, final test source, isolated
binary, raw counter and clean cumulative receipt have SHA-256
`aeb0936d4a67f56d246be03c9cbb78563307d67e839173bc5181950eaa59ef11`,
`6687f6342669135b4193e5df193a657ab96a640f54821f9689c663058e381c61`,
`a3adc7e80fc56a1dd25bdb35dd9cbf091a6b39fc97b532007b90ed0b384a7a0a`,
`a7146e307fa6122ef6f2fb5424fbec90f07d5972f7a7e2146efac8869cafca13` and
`292961c14bd1290efa1be9227562167af16e7b49f7ae38fffb5507c23ac59ad8`. The receipt adds 87 `CLI.Init` lines
beyond the preceding accepted lifecycle receipt, reducing its deferred gap from 296 to 209. A guarded workflow
initialization case that passed but added no line, a wrong suite prefix that ran zero tests, and the first warning
fixture draft that failed its assertion are excluded. The clean receipt is queued beside the lifecycle receipt for
the single final reconciliation; the published aggregate remains deferred.

Two exact image-generation cases now cover the public Qwen-Image prompt encoder and malformed prompt-cache
recovery. The first prepares the existing tiny Qwen3-VL fixture with enough context for the real prompt template,
proves that `Encode` returns one unnormalised state row per token after the system turn, and passes 1/1. The second
proves that a complete header with another magic and a truncated cache file both read as no cached rows, and also
passes 1/1. Only `model_runner-qwen_image-prompts.adb` was rebuilt with coverage, then only
`tests-image_cases.adb` was rebuilt before relinking the isolated binary. The unchanged production source, final
test source and isolated binary have SHA-256
`5a590e956bceec2f5f647b4b52e148e9c444dad903c59924e4255272d06cc669`,
`4b2c6ddfc08f76c0116863a6ca1687523ba5afda4c3704044d5d39be4628744f` and
`b4fa16fa38aa3939ed5706bbadee0b426d235824aad80f32507d3808d905559d`. The encoder raw counter and clean receipt
have SHA-256 `c7bc27cb1f0371cc6c4f3e912b7099942928d7b32b34b7eebc83a967a30b928b` and
`7b2a3b2fffbcbb74d532481fc56455821225c2593d44fb746cdb83ab27b07fb9`; the cache-recovery raw counter and clean
receipt have SHA-256 `70303dba40f275c4ced91cc5e4fdd2d0e7ae5a8539efff8a9aac1ee8e996f970` and
`c00263d604dc6bf276ec11fc9fc55b379c1bac41a63bb7aea4d9988706e8dbbb`. They contribute 13 and 6 distinct
`Qwen_Image.Prompts` lines, reducing its deferred gap from 136 to 117. The first draft used the tiny fixture's
default context and correctly failed with `ARCH_CONTEXT_TOO_LARGE`; its counter and a compile-only missing-context
clause correction are excluded. Both clean receipts are queued for the single final reconciliation; the published
aggregate remains deferred.

The exact small-Qwen-projector vision case now also crosses the public pictured-prompt path end to end. Its
deterministic projector fixture can write the text model's width and the production thirty-two-pixel patch/merge
contract; the tiny Qwen3-VL vocabulary now carries the real `<|image_pad|>` special token. The case proves alpha
compositing, accumulation and labels for two pictures, vision-row insertion, returned prompt rows, overlong plain
and pictured prompts, given-row accounting across two text batches, failed-row cleanup, and clean rejection of an
unaligned picture or incompatible projector. It passes 1/1 with zero failures or errors after rebuilding only
`tests-vision_cases.adb` and `tiny_model.adb` and relinking the isolated binary; the already instrumented production
unit was unchanged. The production source, final vision test source, final tiny-model fixture source, isolated
binary, raw counter and clean receipt have SHA-256
`5a590e956bceec2f5f647b4b52e148e9c444dad903c59924e4255272d06cc669`,
`aeca457b744fe441ec076624b443426fbb04c4dd0fcaca384dbf3d60f6442800`,
`91d03c3aff1854ffad0a006a7d92320a4b0cb2f2e42d1a0ed2cfe1b5b9eece67`,
`90601989a89dc9e1468ae73bb515d66b206ecd6b2e66ed84fb0d2e8d0091a2d6`,
`1de10074efef01021b02cc06debeac773e50f393ecba20c377a100d1a1d84ddc` and
`562b742104b4ad684dee37fbbef4ab4db2e93455948b1302400292487d4ec315`. The cumulative receipt adds 103 distinct
`Qwen_Image.Prompts` lines beyond all preceding accepted evidence, reducing its deferred gap from 117 to 14. The
first projector draft correctly exposed the fixture's four-pixel-patch mismatch with the production contract, and
the second exposed its missing image-pad token; both failed exploratory counters and the intervening compile-only
type and warning corrections are excluded. The clean receipt is queued for the single final reconciliation; the
published aggregate remains deferred.

An exact CLI transcription case now prepares the deterministic Whisper fixture and hears the shipped JFK wave on
the processor in both output forms: timestamped segments and words, then the plain transcript. The plain run leaves
the backend unasked and uses two workers, proving the small-one-window CPU choice and worker-pool path. The same case
also proves required model and audio diagnostics, unreadable-audio cleanup while an early device open is pending,
and unreadable-model cleanup. It passes 1/1 with zero failures or errors after rebuilding only
`model_runner-cli-execute-transcribe_command.adb` with coverage, then `tests-cli_cases.adb`, and relinking the
isolated binary. The unchanged production source, final test source, isolated binary, raw counter and clean
cumulative receipt have SHA-256
`1f09170230f4369072881a8af2271f18540c4fb326e5e52152b81cedd326f394`,
`5f85d4bc49f0697e97d8ff0aa59701a714d7e1b55227ee61f4a4e423525a0b29`,
`06ba7cb191ebe71a51dc732bec9c37f6820c4a8048d8f4c4682b49b3f356b7a4`,
`49787d6a9e77e17217e08595e5f9480e6347fd15bb40618f959d7a9ad114af45` and
`c8d8a68d25c50f1ab1a594fd99a842bf069d52c88a33d29055d444e8e7f15dde`. The receipt adds 81 distinct
`CLI.Execute.Transcribe_Command` lines beyond all preceding accepted evidence, reducing its deferred gap from 100
to 19. The first draft correctly demonstrated that `--speech-max-seconds` is a refusal ceiling rather than a
truncation request; its failed counter is excluded. The pre-existing exact device-refusal case was replayed and
passed but added no line beyond the new cumulative receipt, so its receipt is also excluded. The clean receipt is
queued for the single final reconciliation; the published aggregate remains deferred.

The exact shared-selector case now also proves upward cursor movement, malformed-CSI prefix consumption, editing
or clearing a filter left by a refused choice, and ASCII fallback matching when a stored label is malformed UTF-8.
It passes 1/1 with zero failures or errors after rebuilding only `tests-cli_cases.adb` and relinking the isolated
binary; `model_runner-cli-choosers.adb` was unchanged and already instrumented. The production source, final test
source, isolated binary, raw counter and clean receipt have SHA-256
`f31f4c59bc61629ed908daeae5591e1b9dc2e8c387b027850a12eb59eea4c72e`,
`9aa9256efb092fef884494657ef61c716705756cc0a87226a5ef026f436b9f26`,
`1a74dc3b8d1273649ca25cb03fff9babaab843b9b2d12af12f4648678af9a960`,
`b3303ed31fc5ecc93af1f5b15314e2df45d42232cb96619ce9a713b527b576e8` and
`85541669a2fa7e438b4adf9c519f842497b349624f4fe56044037d3e1ce7c911`. The receipt adds 16 distinct
`CLI.Choosers` lines beyond all preceding accepted evidence, reducing its deferred gap from 465 to 449. The first
draft left the selector finished before a later assertion and its failed counter is excluded. Replays of the
pre-existing backend-refusal, backend-state, workflow-acceptance and unextended selector cases all passed but
added no accepted line, so their receipts are excluded. The clean selector receipt is queued for the single final
reconciliation; the published aggregate remains deferred.

The focused current-source mutation campaign then found two additional controlled-input defects that the frozen
coverage binary could not qualify. Seed 1200 case 793 first raised a validity exception while `Numerics.Sqrt`
classified a NaN. After narrowly suppressing only validity checks inside the seven numerical wrappers, a direct
strict regression passed every wrapper. The next campaign raised at a raw SIMD lane assignment in Quantization;
the four raw accumulation entry points now admit arbitrary decoded IEEE bit patterns until the existing folded-result
check rejects them. Bounds, range and overflow checks remain enabled. The final isolated current-source campaign
passed 2,000 cases: 1,256 accepted, 594 rejected, 150 bounded, 1,226 prepared, 1,216 ran and 420 used the device, with
zero escaped, invalid accepted, slow or internal outcomes. Only eight new lines in byte-identical GGUF/Templates
sources enter the frozen-universe projection; nine lines in changed Llama/Numerics units remain deferred to the final
exact-source reconciliation. Full hashes and the failed-to-passing sequence are retained in
`/tmp/phase12-current-fuzz-evidence.md`.

The one-round device-tuning path also now has an explicit `--anyway` correctness-only mode for a busy host. It cannot
be combined with `--write`, so neither a profile nor a timing qualification can be published from an unqualified
run. The first correctness sweep found an out-of-range final score request for candidate 12 where the candidate range
ends at 11. After repairing that bound, the unchanged shape sweep passed product, attention, packed-cache and combined
replay on the local AMD Radeon 780M Graphics device. This resolves the correctness defect but not P12-B013's aggregate
timing gate. A relink against the already-instrumented current library compiled only the harness and passed the same
sweep after proving that an unqualified write is refused; its one source-applicable `Platform.Device.Tuning` line is
included in the deferred projection. The current command registry compiles strictly and exposes `--anyway` in both
its option set and usage text, and the README/owner tuning plan now state that it cannot qualify timings or publish a
profile. Source hashes and command semantics are retained in `/tmp/phase12-device-tune-evidence.md`.

Performance evidence is requalified for the current numerical repairs without relabelling the historical result. A
reduced workspace at `/tmp/phase12-no-adapter-latest/model_runner` replaces exactly the eight production bodies that
differed; all 586 eligible production sources and the owner match binding
`8153abdd7b87202b6964904c5f625d25c2ffae9b460d0077a5b938eadc4490d9`. After the broad build was stopped, focused
GNAT 15 compile-only invocations rebuilt the changed closure, then both probes were bound and linked against the same
nineteen present dependency archives. Their SHA-256 values are
`ffc2ff7800a0db39a5fbce8ea66ab7716b1519e4fb6d0186fd6bd0e1df91e285` (historical) and
`961b31a3e587b4144e7efb32574cfae51636ad8e543a3850f2100db46c7d0358` (current); the dependency-manifest SHA-256 is
`02f0696199a49e8ba57d2363f36ef30ba085e9485c472e3f2193cca219e23d92`.

The admitted current-source campaign then passes all 28 fixed samples, including output digest, workload, mode, RSS,
resource-limit and host-guard checks. The two independent prompt/decode paired-median ratios are
`0.168894676582453`/`0.455511982713934` and `0.218389957601717`/`0.430064869704854`, below the unchanged `1.05`
limits. It completes in `257.89649605751` seconds. Before/after input manifests are byte-identical with SHA-256
`61bb04d882dc8c022bab064b29ddf92964b942df96b7f5039e44e2d625a831f0`; the plan, launcher and final result SHA-256
values are `e1f9f7121ab9567c8ef49dbb8c8dcf1ee2f87278b7a93b0ac81edae883c6eadf`,
`58dc743e67a3f740f3aec59d0db25de30aba01e794c4ea468d27007fec057b53` and
`af90cd480220f3cad217eb3ae05f5bb561b7068721c2ae69824fe805e75efd33`. The complete receipt is
`/tmp/phase12-no-adapter-current-run-20261205-01`; this resolves P12-B015 for the exact current binding without an
aggregate-suite rerun.

One owner-current bootstrap lifecycle case had outgrown its older production coverage receipt. The isolated harness
recompiled only its workflow parent and focused driver, then the exact case passed 1/1. Its clean counter adds 48
previously missing `CLI.Project_Commands` lines and 40 bootstrap-command lines beyond every queued receipt. The owner
test source, run-time focused binary and new gcov JSON have SHA-256
`ccbce55a243e82c59b615e5a17f3dbf64b628c2580d546eb8f555dc17cbee746`,
`4f8ad7612e8dafca822b420a70a3fae4b93ef6bd581b6711060a04b46f69b44d` and
`0706c17ec93b189e5bdd16a670982555fba64356cd1cf9f8aad27ceed54e4eb0`. Four other refreshed owner-current focused
cases also pass but add no line beyond the existing union, so their redundant receipts remain excluded.

The owner-current case was then extended with a document-retirement issue matrix and a requirement-verification path.
It passes 1/1 against the isolated current production build and adds 57 distinct lines: 55 in
`CLI.Project_Commands` and two in `CLI.Intents`. The owner test source, focused binary, project-command receipt and
intent receipt have SHA-256 `41199104bac3064494f0c56439b29a938af6baf606703b9f28c50438e73acc39`,
`8db6e8fa0bf7983ddc5aad42a0cece7b3568a76130d1ce5f68937361ccdbb30e`,
`349d4285e224aac46fa9508e934eb295bd6a8db964a575b30d5539afb7176c0e` and
`62c953d9757f7e50e5d493749341c2b6ecbcda122f031374e2880e08250d6663`.

The owner authority-lifecycle case now also retires a ruler whose successor carries the same setting as a secondary
ruling, removes a secondary ruling, and promotes a remaining secondary ruling into the primary slot. The exact case
passes 1/1 and adds 40 distinct lines: 26 in `Framework.Intent`, 13 in `Framework.Authority`, and one in
`CLI.Intents`. The owner test source and focused binary have SHA-256
`8c447889a22aa5a2f8149bc12f2cf1dd0d3b00e146b80cb5dd5378ee2a56598d` and
`d6e5fef2ca8e0d423c2d1a5adfe7ab4b14824a76e182608681cfe5eb7d323987`; the three contributing receipt SHA-256
values are `355b34009746c88a80c3e300091e69e5b5cbbfa37785cadae70b31c68f764c52`,
`e25b16d22123c7b3794b3f171a392403c7177b32ffad20e722864f7202a0c407`, and
`b0779fad7c780a8eb08eca756c33cc524e0bb70dafc80a43f11ef76d809546ab`.

The owner intent lifecycle case now also rejects renumbering an absent source identity and an invalid target identity
for all three registers. The exact case passes 1/1 and adds eight distinct `Framework.Intent` lines. The owner test
source, focused binary, and contributing receipt have SHA-256
`b91d836926fa9f3a8b1f920700e8cdf125225ab2481c2bdc17950b5fddc2c632`,
`250849d3ac87a5ab3bb33dbd37b195f76d4fcd0d6052dccac16a916da2df88ae`, and
`d5cfa09fe53ac8de2186f6dab78c3ea783d6a10175547d200905452969c70d9f`.

An isolated PTY run then enables native Code Health and its on-edit hook through the documented settings file, opens
the exact current tiny model in interactive mode, reaches the prompt, and exits normally with status zero. It adds 33
distinct lines in `CLI.Execute.Run_Command.Do_Run.Run_With`. The instrumented binary, settings file, model, and gcov
receipt have SHA-256 `2529a84d7b79a4d614446289678d125a8c4a939085b2a0bd50f7502702285bbe`,
`af5efb1cd12f986332c4be12bcd8c26790330074333bba8336706cb9744edc74`,
`eaed03be304400fc1114e245a802bccfc56c0b0070eda8ef81cd732c225ac10b`, and
`e4d2239b2bd908ec026d419b2457b6eb3c7d0061575ed737029702508b5ab72d`.

Two further isolated PTY runs exercise the real interactive command loop and one complete tool-loop turn. The first
runs help, settings, context, statistics, system-message, tool, job, MCP, reset and exit commands; the second submits a
prompt, records the unavailable and repeated tool-call outcomes, reaches the next prompt, and exits. Both exit zero and
together add 71 distinct lines after overlap: 65 in `Run_With` and six in `CLI.Interactive`. The instrumented binary
has SHA-256 `232847070506b090ffa7bc12f7c3be3b0f3418fe5fc27817319a8ded8e5761ea`; the command-loop interactive receipt and
the turn's interactive/run-command receipts have SHA-256
`72ca0bc85671f0a225e5808fab2f187b3f9d0046a8347a09095b10539f0dae8d`,
`0fe2cce3c1d629950771b1ed5d33946c40277080a37d2406b8cb0fc10bfb82f4`, and
`7f3264ef76a895f61237c5c478f1ddbaab6a22b027ab3324ae4c03b6f92b53ea`.

An extended zero-exit PTY case then covers shell execution, background-command submission and job inspection,
conversation save/load, plan toggling, compaction, tool-result injection, undo, and missing image/video inputs. It
adds five further distinct `CLI.Interactive` lines; its interactive receipt has SHA-256
`35270969f144b3e0119a126961d35956b36917a2bd70b200d29753cf89806e01`. A separate zero-exit run proves the
successful background-job path with an isolated writable cache, observes job completion, and reports no remaining
jobs. Its interactive and run-command receipts have SHA-256
`4489e8cd283697c9ba33319686e36b3b95a6a6457b1aba7e5e4d49c395480aaa` and
`3b12d7ef345ffc9baff23f42c8ad020632106e0852ad880768c991689f74475e`; it is coverage-redundant and is therefore
not queued in the aggregate.

Two more zero-exit PTY matrices cover an explicit seed, same-model selection, shell usage errors, invalid plan syntax,
tool-state variants, a live background job, an open reply limit, missing and extra media operands, no-projector paste,
and model-picker cancellation. Their interactive receipts have SHA-256
`4ea926a1676aa5cd7c772c1df44c21dbf414c34fe434034df77b9c065545f39b` and
`36aab945167e64afc3ebc32d7ed0871cd26139ff9c2a4abca61c33daa3822930`.

A new focused owner case also validates `/work` settings and selection before an agent starts, executes two ready
tasks as a planned batch, then reports both blocked tasks as not started when explicitly named. It passes 1/1; its
owner source, focused binary, and `CLI.Work` receipt have SHA-256
`af35c0cb2279fdaafd548d6ec4ed198adf8404a62fd92a4c4303ada62edaf997`,
`4db31a359ee77e4730b25b7680e26c708500053cbd05b7a13324052a1ccd7816`, and
`a8b0251f0cbf559079ee1935e6be0e8f693bc0150259cdca3698bb8c71e3c925`. The existing given-agent case also
passes with narrow scoped verification; its receipt is
`ff3ec1e4ddaf3bf6357a01e95d6990c8ee84d1257b7719ce61f57b649b262405`.

Finally, two isolated inference cases pass for a wrong draft and long hashed n-gram drafting. Their exact
`Generation` receipts have SHA-256 `e65b3b2ce3527f47619d9629209abe6a271d3e031e86a09fb6767af0a239f29e` and
`5d4466e965c0a6bdf93feba8f97ee2c24b12ad287e0d32800f42107b84e54bba`.

A focused verification owner case now also retains an error cause found before a failed check's tail, truncates the
tail to the requested line count, reports a shared ending once, distinguishes a missing referenced log, fixes all
applicability labels, and proves that a shared deadline keeps no partial evidence. It passes 1/1 and adds 47 exact
`Framework.Verification` lines. The owner source, focused binary, and receipt have SHA-256
`ea8ef1a779f53a61b9ea17c374fa636ac3b65ba0749629cb6c7a888c746c9070`,
`44a68969b4ffc2aa09e9e59f06d47848131618e3a455dbe41358479d448f86b0`, and
`e1a80f2f3217b83b0bd9c12d71f0cbf214bff377ce5129c8a658df8d738d2ab6`.

Two repository owner cases then pass independently. The scan case exercises additional language classification,
adapter identity, paths outside the project and Windows-style component roots followed by another setting, adding 21
exact `Framework.Repository` lines. The declaration-extent case covers split and quoted Ada declarations, block
comments and escaped literals in brace languages, bounded Python headers, all-space input and incomplete C text,
adding 26 more. The owner source and focused binary have SHA-256
`09898ed820fa1859df18f9aad8b0617fe131b33c05f86fe92d99c86b285798f4` and
`e8e13f27501ce5b6405f0ad9070e319a352666cf430b29282d0cfa06fea078d6`; the two focused receipts are
`7811730840d96c1a2439f9f021b6db1be72d9f1fcff4772691f4daa8cacb240e` and
`9f1d091349d7d6401f309caea87029fb7e0565cb21a8267cd85b1128885b42ea`.

Five further owner receipts pass: parent/sibling context and registry-fact retrieval add 35 lines, explicit configured
profile planning adds 10, unreadable/closed consistency state and wrong requirement references add nine, and task-field
identifier/path schemas add five. The focused receipts have SHA-256
`c28057e2a9ede23c96130ebc90442fad2d7e02df6f7dc8ca2e41e3eeb3540802`,
`9fa086d369f3995a1027a831597e4696873d52002d3bfe4bcb73cdbafc55f831`,
`c8949f42af6d0584f99c5cf7b41b3ee4256ce560d28a7a9435e7aab505c5fdd0`,
`851ea693bb732e4317a66e46cfcb80df34313150ca7c565dbfd40c8538b51983` and
`3370c4a86ea19227c05bc9b7c8300d83e7614e37ca280283e0d8f6453d816218`.

The Code Health diagnostics contract now additionally exercises all required and bounded fields, project-root and
related-path confinement, secret redaction forms, deterministic ordering, conservative equivalence, all severity
serializations, provenance limits, canonical round trips, malformed evidence and fingerprint verification. Its focused
case passes and executes 315/316 lines (99.68%) in `Model_Runner.Code_Health.Diagnostics`; its gcov JSON receipt is
`/tmp/phase12-code-health-diagnostics2-current/model_runner-code_health-diagnostics.gcov.json.gz`, SHA-256
`2db59111811465ba831637f3060a8c9c793436cc57ddba6997b28bf2c53e8e38`, and contributes 91 new union lines.

Four more focused contracts pass and add 128 union lines: permission ambiguity and shell/session sandbox intersection
(34), observation bounds and normalization (14), C/C++/Rust/Python adapter forms (71), and explicit Ada-provider
snapshot/cancellation/timeout outcomes (9). Their gcov JSON SHA-256 values are
`c7dbe2db78aebc09a43a2ea7661f187fa01c4f1de785ce1ea1bea7b2f7ec8d1c`,
`e8ef4d399f5b060933433d1ef33cf1bba107510c39ae72ec516a79714a0d0dab`,
`b9e81fd02799ea00ff2e9a72b9ada8caf912e129cb725c9ea7c60e0e886f6038` and
`f75e196701b84d5300ab9216bfc5bafc4a953a44dbb9ba4735c07e3a2c76dd21`.

The deferred coverage union is then regenerated from all 608 queued focused receipts instead of incrementally
estimating their gains. Every ordinary production record is accepted only when its source SHA-256 still matches the
frozen emitted-line baseline; the three intentionally changed CLI/Framework units use their separate exact transition
receipts, and stale records for later changed numerical units are ignored. This recovers 6,220 distinct lines in 75
unchanged units beyond the frozen baseline and replaces the previous projection with 144,289/163,610 executable
production lines (88.190820%), leaving 2,960 lines to 90%. The receipt and reproducing helper are
`/tmp/phase12-focused-current-union.json` and `/tmp/phase12-focused-current-union.pl`, SHA-256
`31728fb5658c4575afe40167eb7a211f6810554a75ae8a91c44669491fcc4d4a` and
`26f89f5521b5bdbcdba6994f1926004a490d060cd6fc567d43dcd535dabba1ed`. This remains a hash-fenced projection,
not the final current-source coverage pass, because Numerics, Quantization and the Llama token body changed after the
frozen universe was emitted.

Further focused owner-current tests pass for Python call literals and malformed expressions, bootstrap document-format
edges, verification note/info normalization, template control escaping and time/JSON decoding, workspace integration
guards, and built-in mixed argument types. The workspace case proves that control-character filenames and abandoned
workspaces are refused; the template cases retain ASCII controls as JSON escapes and decode uppercase Unicode escapes;
the bootstrap matrix covers decorated labels plus Markdown, RST and AsciiDoc variants. The contributing bootstrap,
template, workspace, verification and built-in gcov JSON SHA-256 values are
`c90c54fdbd5f92bc1da3da47c4a0a7595a371a64efec7829a67632000637c0d5`,
`f83fd83cce67dbd9d163674c55f1af1c4a204340113f44924080a01fe30ca319`,
`156987e9dc725aa9605bd6ebb0010b1e816c218372256e3aaab305a355e504b7`,
`9aa8097f2580fafb43e881989f1b105dd5b8dada5a5efc1441781bd41c37f7e6` and
`ce1d3b4cd167c7d2e7a46ce2901456891e46c13642e56467a705d1a348bfa9b4`.

The deferred union is regenerated again from 614 queued focused receipts plus the three exact transition receipts.
It now recovers 6,353 distinct lines in 77 source-matching units beyond the frozen baseline and projects
144,422/163,610 executable production lines (88.272111%), leaving 2,827 lines to 90%. The receipt and reproducing
helper remain `/tmp/phase12-focused-current-union.json` and `/tmp/phase12-focused-current-union.pl`, now with SHA-256
`6e085e2ad1dee9f7219426a4639d1ce8e8ae242256881b6603c5f792810a36d5` and
`1e0d99e296f01e89c7dd7e65deff0a0e67109711d5b6615747778f5f3ada0feb`. This is still a hash-fenced projection,
not the final current-source coverage pass.

Three more focused contracts pass. The tools-family case now covers typed MiniCPM values, control escaping, malformed
nested arguments, CRLF Qwen values, call-pool bounds and the maximum call count; the sampling case proves that every
model-file sampling key fills an unset caller value; and the editing case covers directory reads, empty and no-op
edits, invalid line ranges and ranges beginning past EOF. Their gcov JSON SHA-256 values are
`a0bf784ee622d7751d11dd40a59be3f67422b11c1530f6b18fd6809e2a7edc92`,
`0696451645b7cad3822d53064973fa86357d16141fa526be18b1e1e3cb653819` and
`12a0bc30d9f86c65038c06872bad4505f0afc64e7ec4a9a406099fc0d29f2f06`.

The deferred union is regenerated from 617 focused receipts plus the three exact transition receipts. It now recovers
6,432 distinct lines in 79 source-matching units beyond the frozen baseline and projects 144,501/163,610 executable
production lines (88.320396%), leaving 2,748 lines to 90%. The receipt and reproducing helper remain
`/tmp/phase12-focused-current-union.json` and `/tmp/phase12-focused-current-union.pl`, now with SHA-256
`b3537926e2308a30ee6345713a596bee56ce07267678ff2d7295d4f77b3baa9e` and
`9f0b0054ddd04afc4ba4d2a678651deb2c8c5510fb0d528c79409c4708a7a0f2`. This remains a hash-fenced projection,
not the final current-source coverage pass.

Three framework and Code Health contracts add current focused evidence. The registered consistency check now reports
the deliberately broken project through its public entry point. Evidence validation refuses incomplete bindings and
invalid state/check combinations while retaining environment, profile, project, generation and invocation
applicability. Workspace change recording now proves the net results of create/delete, delete/recreate,
modify/delete, restore and rename sequences. Their gcov JSON SHA-256 values are
`883bce4e5f499d7a45f96b1720fdb05613da00505bdf86594a3e3df859b97e2a`,
`5fa1d1497e04a37ecf143d46126ec4e883db05746ae820ee3437d43122196b1f` and
`aa6c51a5b6284c66ca5a4b494f470ed7455639e9d1820d329c5fa6cdba526d7a`.

The editing contract additionally covers missing files and folders, empty search patterns, directory search refusal
and bounded regular-file hit results. The Ada provider contract covers missing analysis roots, quoted source and GPR
paths, absent project mappings, unavailable affected-test mappings, explicit affected tests, cancellation, timeout,
missing runners, live manifest checks, unavailable language-server analysis and reusable/non-reusable cache
fingerprints for project, proof, manifest, source-quality, test and editor checks. The contributing gcov JSON SHA-256
values are `4d02d5b2b5f05afc10fbd37469e8b61e1c6d62837d418dd1c34c9c63f818579e` and
`c8cfd52782dd4ef6857a430193f2817176663a6adb7ba37882bcc5256fcb13a7`.

The deferred union is regenerated from 623 focused receipts plus the three exact transition receipts. It now recovers
6,540 distinct lines in 81 source-matching units beyond the frozen baseline and projects 144,609/163,610 executable
production lines (88.386407%), leaving 2,640 lines to 90%. The receipt and reproducing helper remain
`/tmp/phase12-focused-current-union.json` and `/tmp/phase12-focused-current-union.pl`, now with SHA-256
`62bb70cd2acf97f462c2714885ae3408357a1a67b7457c7483f849a556e9faa1` and
`a19f7640cdfda281371c7c38a6eab44e45f09c718fd1122c9b14c3d245074d72`. This remains a hash-fenced projection,
not the final current-source coverage pass.

The language-server adapter boundary exposed and repairs a provider status-loss defect: `Run_Analyzer` could set a
schema violation for an invalid analyzer result, after which the Ada provider overwrote it with success. The provider
now returns before finalizing a result whenever supplemental analyzer validation fails. The focused Ada provider
contract passes with the new regression and the exact changed body covers 588/621 emitted lines (94.68599%). Its gcov
JSON and exact transition receipt have SHA-256
`28068f7c6493f36f2053983df7fa4a78147f794d89db4ee7237f5e6314e9ea7e` and
`21db02fab9fa4e100de66012d314308a710f388c144aaa39d6cd5a30475a2bce`.

The deferred union is regenerated from 623 focused receipts plus four exact current-source transition receipts. It
recovers 6,475 distinct lines in 80 unchanged source-matching units beyond the frozen baseline, replaces the changed
Ada provider with its exact current emitted-line universe, and projects 144,602/163,588 production lines
(88.394014%), leaving 2,628 lines to 90%. The receipt and reproducing helper SHA-256 values are
`ad437d850a273b6c9882c1b64aa59b1b0b1dfb5f0a5aaa6875b77cf6b275b9a8` and
`ffd1be57099c383149bb9c38df39281cd5f7c0a2ac9349577286a101a6b7236c`. This remains a hash-fenced projection, not the
final current-source coverage pass.

Two further Code Health contracts pass. Interactive execution now explicitly covers uninitialized runners,
non-root directories, unsupported resource isolation, expired deadlines, cancellation, environment intersection,
combined standard streams and framework runners whose source binding failed. Evidence persistence now covers every
completed state, operational check outcome and conservative finding classification, and rejects corrupt kind,
generation, level, state, applicability context, provider execution and check-status records. Their gcov JSON
SHA-256 values are `8faad25bbec50a4f00bd522e7e0b3fb08a1bbb44b5a0dcacb4e31ad075c48744` and
`5eed456b902fdf6fc25132272c2eaec355c9895e6b9479c37c0f5e94f94ee6b7`.

The deferred union is regenerated from 625 focused receipts plus four exact current-source transition receipts. It
recovers 6,532 distinct lines in 81 unchanged source-matching units beyond the frozen baseline and projects
144,659/163,588 production lines (88.428858%), leaving 2,571 lines to 90%. The receipt and reproducing helper SHA-256
values are `d5a34640175e2fa51ef1fdf93c6e64f343303f7a3112c65b213f6de049151e73` and
`dd3122e2da8a85a20bc62f607170ef819ce72c06a2d57e1fc4860bea4e878366`. This remains a hash-fenced projection, not the
final current-source coverage pass.

Five more focused contracts pass. Evidence round trips are immutable, current, reusable and task-bound; conversation
rendering covers malformed and boundary shapes; derivations distinguish stale, corrupt and unknowable inputs;
snapshots refuse non-directories and do not follow internal directory links; and modern template semantics cover the
remaining boolean, comparison, numeric and filter edges. Their gcov JSON SHA-256 values are
`6ce492cac6decd3e9f7a034f807238c7a7728c9b8a2b3d62a46c893b4155865a`,
`2d952f135966a208d10b28880090b051b93cb9b3bf3a0bfa583ef83fe75e73a2`,
`291c2f0e05144e521bd551fb1138c961eafd5d1237f861419664aba6cd8cb769`,
`5088ca4ecfa304e4c0277aa21703f6b4fd4ad2a28870bd268725bc077b5bc6f8` and
`b1d289e56df33fb55024dddd8933bb44fcd7b6da92e0bb265b9de31c93d954ad`.

The exact current-source CLI Tasks transition now passes the persisted, tree, transition-matrix, lifecycle,
revision/split/reopen, project-lifecycle and CLI command contracts. It covers 4,063/4,758 emitted lines (85.393022%).
The gcov JSON, exact union and reproducing helper SHA-256 values are
`2c03889f32b9b3f0fa323ec853db49c2c892990d62e6127314238cd8a156e1f1`,
`9ce5f0f7f25ba2fcd31fa2238a4d28ac5fa7893ad26675f167ffe8c7924b6057` and
`ea29badce3a866242947872302b151ae9ab26b1435228fdab87fec392bde809e`.

The deferred union is regenerated from 628 focused receipts plus four exact current-source transition receipts. It
recovers 6,628 distinct lines in 84 source-matching units beyond the frozen baseline and projects 144,756/163,589
production lines (88.487612%), leaving 2,475 lines to 90%. The receipt and reproducing helper SHA-256 values are
`29e61aa28fec14b00f2d0b1f15cf31aa91739b46c4f72b06fc5f7eb6bead3f93` and
`4efd5a90a2d0ce79c8f036ccd120a275fc079ddcaffa685794a47d9f8b1aca9c`. This remains a hash-fenced projection, not the
final current-source coverage pass.

Verification now fails closed for corrupt evidence, unreadable task and workspace records, open children, missing
implementation or traceability, unknown gates and blocked work completed explicitly by hand. The same focused contract
drives requirement verification through both failed and passing checks, including the passed-but-not-yet-verified
explanation. Its verification and intent-command gcov JSON SHA-256 values are
`5e793db209ad5acdc3eff3be7db78743f027b364ec5b7364c453346bfc956a4e` and
`f805538c5f2b968fd1e2c5625305848b66725989ac23fde0d094151ded6faead`.

The deferred union is regenerated from 629 focused receipts plus four exact current-source transition receipts. It
recovers 6,684 distinct lines in 84 source-matching units beyond the frozen baseline and projects 144,812/163,589
production lines (88.521844%), leaving 2,419 lines to 90%. The receipt and reproducing helper SHA-256 values are
`4ba3c01ff85f55884267ed74838c20aad37a65dab4c0e61570e912b2879ad0f8` and
`92b448154a92a9af7225b5313eca0a4829b8e0f2a15c49cafe9c81322f015bfb`. This remains a hash-fenced projection, not the
final current-source coverage pass.

CLI Tasks now also checks normalized list-state and combined-filter requests and refuses an unknown filter. The exact
transition covers 4,064/4,758 emitted lines (85.414040%); its focused gcov JSON, transition union and reproducing helper
SHA-256 values are `0771a3287258f1f872200e9a06c33a3562988c41fb3c3df8f431e394d9f4da83`,
`39e04bea585d2f5b0265db090da38a7e2d5675100f2d4f72e2166d4958b4df6c` and
`5e99561520c0941706837b6f0995acb02af6a69a8fdaac4f8464c5ceea635cc2`. The aggregate now projects 144,813/163,589
production lines (88.522456%), leaving 2,418 lines to 90%; its receipt SHA-256 is
`223330f281e4982355b6333de0d849a27910df9cd4c30279869d5dfbde8ac62a`.

Verification now also explains requirement standing across empty suites, failed narrow and whole-suite evidence,
subsequent whole-suite recovery, cancelled or rejected serving work, unreadable tasks and implementations that have
disappeared. The focused contract passes and covers 832/2,097 emitted verification lines (39.68%); its gcov JSON
SHA-256 is `eed1515b8774761e147b30da9dfc290a37a10a8f274a3b12bd5dd51a943ad1a8`.

The deferred union is regenerated from 630 focused receipts plus four exact current-source transition receipts. It
recovers 6,779 distinct lines in 84 source-matching units beyond the frozen baseline and projects 144,908/163,589
production lines (88.580528%), leaving 2,323 lines to 90%. The receipt and reproducing helper SHA-256 values are
`7102d2a06b9ecfffd1cca119f951030f3f3fb3e7b8a38e0bb3fe1a4bbf8e2809` and
`8cff99225fd6b9937147296f351b4097df863972fa095195ad27c5deafbdfdb7`. This remains a hash-fenced projection, not the
final current-source coverage pass.

Model Runner commit `4c958a89` recalibrates the aggregate AUnit processor-time ceiling after the suite grew from
1,099 to 1,183 cases. The last quiet complete measurement, 264.09 CPU-seconds, scales to 284.28 seconds for that
inventory; the new 300-second ceiling retains 5.5% headroom and remains a regression bound. The failed 64-spin
experiment was reverted: the exact earlier-prefix/Q4T case remained effectively unchanged at 22.65 CPU-seconds and
its wall time worsened. The validation main and restored CPU owner compile and link cleanly, and the relinked binary's
focused build-identity case passes 1/1. This calibration does not replace the required final aggregate run.

The seven failures reported by the current per-case profiler have been replayed against the relinked validation
binary. Paired campaigns pass 11/11, supervised adapter learning 11/11 and native workflow commands 29/29; their
three reported isolation/summary failures and workflow failure do not reproduce. The two reproducible release-gate
failures are resolved: an orphaned warning log for a generated source that no longer exists was removed, and Model
Runner `f81f332b` moves the schema grammar, generated reply and guardrail command copy off the run-command stack. Its
maximum frame falls from 283,136 to 194,128 bytes; all 14 release-gate cases and focused schema, JSON-output and agent
guardrail regressions pass. Model Runner `e793bd70` resolves the remaining selector failure by preserving the test
binary's absolute path before its pseudo-terminal child changes directory; the exact resize/secret-input case passes
1/1. No nonempty compiler diagnostic log remains. These focused results clear the known failure list but do not
replace the final aggregate run.

## 8 December coverage pass: visual history, verification and initialization

Five new Model Runner AUnit subunits add 1,020 test lines, plus 30 registration/declaration lines in the owning
test packages. Each new subunit contains at least 200 lines. Production source, contracts and quality thresholds
are unchanged. All five focused cases pass:

- Kept-copy commands distinguish task generations, refuse ambiguous recovery, preserve replaced source bytes,
  settle exact restores and remove only the requested recovery copies.
- Task checks retain immutable failed and passing receipts, parse actual command diagnostics, refuse completion
  while children remain open, preserve failed checks across recovery and recheck regressions independently.
- Initialization plans explain missing nested crates, missing executables and shell authority without running
  the checks, replacing their definitions, granting shell access or adopting nested packages.
- Qwen conversation videos preserve temporal pairing, odd final frames, sampling timestamps, append order and
  replay. Every projected value is checked against the existing independent binary64 numerical reference.
- MiniCPM conversation history preserves independently projected video frames and stills, bicubic overview
  resizing, slice layout, row allocation and replay without duplicate encoding.

The existing 67-case native Inkling group also passes with the software Vulkan device enabled. The deterministic
seed-321 campaign passes 2,000 container cases and 8,000 text cases with zero escaped, internal, invalid,
undocumented, out-of-range or slow outcomes. These runs are coverage evidence, not production-model qualification.
Earlier failed fixture attempts, the unmatched-name runs and their counters are retained separately and excluded.

The new passing counters cover 250 previously uncovered lines in the prior emitted-line universe. Reconciliation
also finds that the current instrumented device body emits 4,823 lines, while the preceding receipt retained only
4,691. All 132 additional emitted lines are included; 82 have positive current counters and 50 remain uncovered.
The source-checked union therefore adds 332 covered lines and 132 eligible lines, producing
**150,231/168,363 (89.230413%)**, with **1,296** more covered lines required for 90%. It remains below threshold.
Historical byte-identical-line carry remains labelled historical; this pass does not turn it into a fresh full run.

The complete receipt is `/tmp/phase12-current-coverage.cHJ7Dj/byte-identical-plus-five-boundaries.json`, SHA-256
`6d476b725beceefd199d5ca2950563f5574bd79f7f42c0a0668642d2fa3f96f4`.
The raw-counter/binary binding manifest is `/tmp/phase12-boundary-artifact-binding.sha256`, SHA-256
`6242902ea3f0f780b6fc8c3e03dc6ce324768a5424db3e9e7f0b3a2dd64cd2c6`.
The source/test-log binding manifest is `/tmp/phase12-boundary-source-and-test-binding.sha256`, SHA-256
`3f0efb0d3f540852d73ec15d016798fd3ac1c19df81d84f81759b928d0cb9176`.
All 595 bound production source hashes match the preceding receipt. Receipt arithmetic, distinct source paths,
per-file covered/uncovered totals, the below-threshold result and both repository whitespace checks pass.

## 8 December coverage completion: exact-source remaining gaps

The final source-checked union covers **151,544/168,363 production lines (90.010275%)**. This pass adds
**1,313 covered production lines**, preserves the complete emitted-line denominator, and leaves zero additional
covered lines required for 90%. P12-B010 is met. Historical execution remains explicitly labelled historical;
this receipt combines that previously documented byte-identical-line carry with current focused execution.

Model Runner gains 3,602 lines across the new coverage suite and half-projector subunit, plus changes to the
owning registrations, fixture writers and subprocess test helper. The final instrumented native executable passes
all **16/16 coverage-contract cases** and the **1/1 half-projector case**, with no failed assertions or unexpected
errors. The build completes without compiler diagnostics. The final completion credit uses only these two passing
batches; earlier exploratory batches and the existing Qwen4 group are not needed for this receipt.

The new tests exercise document provenance and authored decisions; rulings and derivation authority; developer
change recovery; metadata types and bounds; Qwen4 and narrow snapshot serialization; terminal approval decisions;
template values and nested tool schemas; requirement checks; external process accounting and error tails; closed
and malformed device dispatch; artifact capture and reporting consent; replacement integration and failed checks;
write refusal and byte restoration; malformed media; and bounded memory reads. The half-projector case compares
host, device, cached, split, exact and reopened encodes against independently computed binary64 numerical rows,
including padded narrow heads. Subprocess doubles test adapter accounting; they are not real-model evidence.

An earlier hardware run with automatic launch-profile selection failed the reopened numerical comparison. Its log
is retained and its counters are excluded. The final numerical fixture explicitly disables launch-profile loading
and passes on the native device with the same numerical assertions. An optional software-Vulkan comparison was
terminated after several minutes and contributes no counters. This coverage receipt does not qualify automatic
launch tuning, a fresh full suite, or the remaining release gates.

All 595 production source hashes match the preceding receipt; production code, permissions and the 90% threshold
are unchanged. Measurements used Model Runner `eb782d27493f2af1c14b617c47e6199c0d0a62d6` with the test changes now
committed in `70f34651476c2011f54a05d1d5d0652caf65b944`. The receipt validates distinct source paths,
every per-file covered/uncovered total, aggregate arithmetic,
nonnegative per-file completion credit and the passing threshold. Both repository whitespace checks pass.

The receipt is `/tmp/phase12-current-coverage.cHJ7Dj/byte-identical-plus-coverage-completion.json`, SHA-256
`bbabed5b964e7606b429f35881aca471eec7fc19a220484e98add4cd768a3c33`.
The raw-counter, native-note and executable binding is `/tmp/phase12-rest-completion-artifact-binding.sha256`,
SHA-256 `14c50f92b40bfcac8062048330524c3279914fd0bee18784cb1dd8a9823f220c`.
The source and test-log binding is `/tmp/phase12-rest-completion-source-and-test-binding.sha256`,
SHA-256 `165bb40f9b82bd4f929e7c26bc7456c0b0bc57b3cbb0373549ce61410f96983b`.
The final native executable is bound as SHA-256
`e41f6775c82321c8a035bcc40688dbc4591190f8217a3ba198a7653bafd1aecf`.
