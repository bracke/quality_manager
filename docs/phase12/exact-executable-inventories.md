# Exact executable permission inventories

Protection inventory version two retains the native owner's complete octal `111` executable mask alongside the
existing Boolean executable flag. Both must agree. Non-executable permission bits, inconsistent flags, unknown
versions and mixed baseline/candidate versions refuse assessment. Version one retains its original Boolean
representation and digest; its exact-mask field must remain zero. Legacy evidence does not establish exact masks.

A change from `0751` to `0750` changes one executable bit while both files remain executable. Version two detects
that difference, requires native-permission authority alongside the path's other protections, and binds the exact
mask into the inventory and approval request digests. A grant for another mask cannot authorize the change. The
existing permission maximum, operator approvals, revocations and expiry checks remain mandatory.

The retained integration-context envelope stays version one and explicitly carries each nested inventory's
version. Version-two entries include `executable_bits` as an integer. Reopening preserves every bit; malformed,
missing, extra, wrongly typed or inconsistent values fail closed with no partial context. Valid version-one
encodings and digest identities remain unchanged. Encoding nonzero exact bits as legacy evidence produces a
refused context rather than silently dropping the extra information.

The regression first fails on unsupported exact inventories. Passing checks cover unchanged masks, differences
between executable masks, removal of every bit, invalid masks, inconsistent flags, mixed versions, a fixed legacy
digest, durable grants, different-mask substitution and database reopening. A separate failing-then-passing codec
regression covers exact-mask persistence and malformed inputs. Component approval fixtures are explicitly simulated.

These are trusted owner-adapter inventory contracts. They do not capture source themselves, approve a candidate,
or establish any other qualification gate. Actual native producers must use version two to retain exact masks;
the native source-inventory SDK supplies those bits without reducing them to a Boolean.

## Qualification

Forced strict root and test builds pass. Separate stable normal and fresh atomic runs each pass all 36 groups
with zero failed assertions or unexpected errors. The actual native SDK, recovery-reader success/refusal cases,
and five programme-adapter cases also pass. The disposable native recovery fixture remains byte-identical.
All 70 compiler records are frozen before execution. Only the successful serial family contributes its 68
matching counter records; earlier overlapping normal/atomic runs share fixed temporary fixture markers and
are excluded from qualification, including every counter they collected.

The complete independent audit includes all 180 production sources, 50 required objects and 70 compiler records.
It covers 13,762 of 15,189 executable lines (90.605%), meeting the unchanged 90% gate. Independent file and emitted
line inventories reproduce both totals. Public documentation retains exactly the existing 122 warnings and adds
none. Applicable journal flow checks pass. The changed production source audit has zero findings and maximum
complexity 13; an initial complexity finding was removed by factoring the mask predicate, without changing its
threshold. The independent owner release checklist passes using the fresh complete coverage envelope, and its
historical tracked summary is restored byte for byte.

Private source, compiler provenance, raw and accepted counters, failure logs and final qualification evidence are
retained in `obj/phase12-exact-executable-inventories-20261214/`. This source qualification supplies no complete
seven-gate receipt, real-model remediation, integration authority or production activation.
