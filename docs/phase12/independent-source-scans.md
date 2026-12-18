# Independent source scans for TASK-064

On 18 December 2026 the read-only Ada Quality scanner found 4,102
violations in 1,403 Ada files across the five registered projects.
Every invocation returned exit 1 with a structured findings array.
These are scanner findings pending review. They carry no production
qualification or remediation credit. The supervised owner workflow
must establish its own immutable assessment and verification identities.

| Project | Files | Violations | First finding |
| --- | ---: | ---: | --- |
| quality_manager | 290 | 86 | `SRC-03` in `src/main.adb` |
| ada_quality | 212 | 77 | `DOC-01` in `src/ada_quality-archive_json.ads` |
| ada_quality_summary | 52 | 3 | `SRC-03` in `src/ada_quality_summary-criteria.adb` |
| improve | 171 | 54 | `SRC-03` in `src/improve-audit_artifacts.adb` |
| model_runner | 678 | 3882 | `SRC-06` in `src/library/model_runner-agent.adb` |

The private Phase 12 launcher held the disposable scanner database and
all raw output. The scanner SHA-256 was
`c5e6cd41d358d4e754b5c23addc57aa318aca1b30e4ac9a0d18941163768799b`.
The central policy SHA-256 was
`acf898cdc1c3b7bf3a252182603972ee2f2f2211e2081113e3ad9a734100d4d6`.
The same policy applied to all five scans. Configuration and project
permissions remain unchanged.

Each source digest covers the sorted repository-relative SHA-256
listing of nonignored and tracked Ada bodies and specifications below
`src` in the working tree. Each findings digest covers the output of
`jq -cS '.findings'` including its final newline. The scanner's file
count matched the input count for each project. Tests, tools and
other source directories are outside this scan. This scan does not
run builds or establish coverage.

An initial scan of Quality Manager flagged the new request wait logic
in the service. Separating pending grants and queue checks cleared the
finding. The table records the follow-up scan.

### quality_manager

* Revision `94ea765800858ba96451aeade5c3902316c413f1`
* Sources `18aca315915d6d285e6944cb6d8225847b7373d6c594a062b50434567ba3086d`
* Findings `0a2c121c6a3313c438473b596ffe810c6102433805e575c136f6462537b263df`

### ada_quality

* Revision `f947bccc77c43808bf7f33640c9b822877cf338d`
* Sources `fb037d8d00fb3facafb30d9d172a7ae81eac0f4b61738f7ed88799f60995ea35`
* Findings `2b0dc9944253c4f2c0f90ccc13b098c9c0b73c9a376c7e1f43cee136c70d5825`

### ada_quality_summary

* Revision `4efbd49fd3e3cf4e1b9b9f1340dc448bf5888aea`
* Sources `a301ffd870d32de14fcaa0f3083b60ddc648ee4938f96042c61957bf49e510b4`
* Findings `406b394b65168514eb207dc8b16dc164c3c5550b23ceeba70c1950e459e59309`

### improve

* Revision `cfef2a36a831272d5dbb14b348f3f68815b9711d`
* Sources `68237bfe972e75803a1af4ff791af1149f6ad079eb8367d25152664adb49bc47`
* Findings `b16debee79814bec6ea269ac21b69ac5839ef7468b6e48643db13dbbaf023655`

### model_runner

* Revision `3d7b4d3584fb17a2ce769b1d3610b2959c489cb5`
* Sources `d815c92a839bccab6823d3ba7d2f220796c7cd49453a46bb2efda4cdb88860b0`
* Findings `66279242a3d674422e89085a2529c4c2ab3b31fc2d3fc513fccae3a927cf16ca`
