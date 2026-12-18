# Qualification workflow coordination

TASK-12E-02 uses Quality_Manager.Production.Workflows.Observe with an open coordinator
store and a current maintenance assessment. Select either a global remediation or
a release ID. A stale assessment requires a refresh through maintenance. A campaign
lookup returns its existing work ID or defers until work exists. No branch enqueues
a task, approves changes or retries execution.

For a remediated release, Read_Evidence resolves the qualified attempt and the existing
provenance chain, including approval, dispatch, native execution and independent
verification records. The same reader supports file export. The reader checks the
envelope, chunks, digest, candidate, assessment and recorded chain. Qualification also
requires the current source, policy, toolchain and assessment run. Observe returns
the SHA-256 of the resolved bundle. Keep the release selector and digest together
and compare them on each later read. Review_Evidence allows further review only.
It establishes neither eligibility nor a production count.

The campaign and release AUnit fixtures cover shared work, missing selectors,
refresh, repeat resolution and changed policy. All 78 AUnit cases passed with
19,292 of 20,843 production lines covered. No production service was started.
