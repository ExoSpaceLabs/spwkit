# v0.8 ECSS SpaceWire claim-impact and coverage decision gate

**Status:** source-checked requirement applicability *risk review*; not a new
positive ECSS conformance claim, a complete requirement matrix, or a
hardware/node conformance assessment. This document **qualifies** the generic
API scope decision recorded in
[v0.8 interface dispositions](v08-spacewire-interface-dispositions.md).

Source: **ECSS-E-ST-50-12C Rev.1, 15 May 2019**, directly inspected PDF in
`/Standards/ECSS/`; exact filename and Library provenance in
`/Standards/SOURCES.md`. Uploaded PDF integrity is not independently
validated against the publisher-listed checksum.

## Non-negotiable claim rule

SpWKit's existing released claim is only the **seven enumerated
`Software verified` rows** in
`tests/compliance/ecss-e-st-50-12c-rev1.md` (`v0.7-r2`). Those rows
are verified **software semantics of an endpoint abstraction**, not
all of ECSS-E-ST-50-12C Rev.1. No generic assertion of complete SpaceWire
**node**, **link**, **network** or **system** conformance is authorized.

An omitted feature has one of three materially different consequences:

1. **Explicitly optional** in the standard: absence can be acceptable for
   that feature's applicability condition. All other applicable conditions
   and recommendations must still be evaluated at the correct integration
   level. Not supported is not the same as implemented and verified.
2. **Mandatory for the claimed product/profile**: absence is an
   **unresolved gap** and **blocks the broader claim**. A software library
   may not turn a `shall` for a complete node into `not applicable`
   merely by declaring the interface outside its API.
3. **Implemented by a different system layer**: **delegated**, with a
   named integrating-provider/system owner and independent evidence
   required. Delegation partitions proof; it does not waive the
   requirement. Without that evidence, complete-node/system conformance
   remains **unverified**.

We should **maximise positive software-verifiable clauses** when justified
by a provider-independent implementation and cross-backend tests.
However, neither service placeholders nor simulator-only evidence prove
node-level behavior or physical link-layer conformance.

## Source-based conformance risk register

| Source clause | Normative applicability / condition | Current SpWKit software status | Consequence for broader node/system claim | v0.8 disposition |
|---|---|---|---|---|
| `5.6.5.1a` | Distributed interrupts are **optional** in a node/router. | No generic distributed-interrupt API; not claimed. | **Omission alone is permissible**; `5.6.5.1b` recommends unsupported nodes ignore codes/requests. When interrupts **are supported**, `5.6.5.1c-e`, `5.6.5.2`–`5.6.5.7` and `6.1.3` become relevant. | May remain unsupported in generic SpWKit, **conditionally accepted** subject to actual-node provider evidence; not `Software verified`. |
| `5.6.6a-e` | Mandatory components/host-facing packet services of a conforming **SpaceWire node**. | Endpoint packet-service software subset verified; no complete physical node. | **Full node claim blocked** until an actual node/controller/provider and corresponding evidence exist. | Maintain software-subset claim; require composite evidence for node claim. |
| `5.6.7a` | A **SpaceWire node shall provide** port management parameters from referenced data-link, encoding and physical layers. | No complete ECSS node parameter set and no evidence that one integrating provider implements it. | **Mandatory node obligation**; cannot be dismissed as mere generic API out-of-scope for a node claim. | **OPEN HIGH PRIORITY:** derive provider-neutral capability/query/control contract or obtain traceable provider-owned implementation and test evidence before claiming any complete node. |
| `5.5.3a` | Required data-link management controls include PortReset, LinkDisabled, LinkStart and AutoStart. | Public start/stop/reset are not proven 1:1 equivalents for all physical controller settings. | **Mandatory for concrete data-link layer**; provider mapping/control-state evidence missing. | Map actual controller controls to public/provider services; identify absent AutoStart semantics. |
| `5.3.8a`, `5.4.11a` | Physical/encoding management parameter provisions use `should`; `5.6.7a` references the parameter families with `shall` at node level. | No concrete PHY/encoding provider in repo. | Provider-specific controls/metadata need explicit applicability and evidence, not invented generic values. | Inventory relevant parameters with the provider and resolve standards cross-reference defect described below. |
| `5.2.6a-d`, `5.7.2a-b` | MIB **shall** provide SET/GET services, accept application requests, manage the layers and allow a node application to configure/control the node and read its configuration, control and status. | No complete MIB in generic SpWKit, no verified composition with a provider. | **Mandatory for a full node MIB claim**; broad exclusion prevents complete node-level claim, even though seven software rows remain unaffected. | **OPEN HIGH PRIORITY:** design MIB integration and define what portable API can own versus concrete controller/PHY provider. |
| `5.7.3a`–`5.7.6a` | MIB **shall incorporate** physical, encoding, data-link and node network management parameters. | Neither comprehensive parameter inventory nor combined implementation. | **Mandatory composite system obligation**; not satisfied by generic statistics. | Trace the parameter set and an integration-level GET/SET service to provider evidence; require actual-node test. |
| `6.5.1.1a`–`6.5.1.2.4a`, `6.5.2.1a`–`6.5.2.2.4a` | MIB SET_PARAMETER/GET_PARAMETER service primitives and their behavior. | No complete exposed service or demonstrated provider mapping. | Node management service functionality is **unverified**; avoid a positive service-conformance claim. | Evaluate stable, size-versioned management provider interface **before v0.9 freeze**; implement only evidence-backed fields and semantics. |
| `5.6.4.1a-b` | Time-code support is **optional** in nodes/routers; unsupported nodes **shall ignore** received time codes. | Some software backends advertise six-bit time-code semantics; physical nodes untested. | If node supports time codes, relevant `5.6.4.3`–`5.6.4.9` register/master/sequence rules apply. | Preserve v0.7 limited time-code service claim; no full node engine claim until provider HIL. |
| `6.1.2`, `5.6.4.2a` | Time-code service primitives and six-bit values for supported profile. | Tested software-service part is already one of the seven scoped rows. | Software subset **does not prove** full concrete node time-code behavior or PHY. | Keep positive scoped claim, explicitly separate provider evidence. |

**The "node/system claim" column does not mean the generic SpWKit
software-only v0.7.0 scope is invalid.** It identifies why the broader
claim is **not permitted without additional evidence**. The standards
requirement remains traceable until actual implementation and proof.

## Discrepancy in the 2019 standard (do not silently fix the text)

The directly inspected edition contains a **cross-reference inconsistency**:

- `5.6.7a(2)` and `5.7.4a` refer to `5.4.9` as encoding-layer
  management parameters;
- the standard **labels `5.4.9` as ESC error** and labels
  **`5.4.11` as encoding-layer management parameters**.

This appears to be an editorial cross-reference error, but **no
authoritative correction has been verified**. Record both references
verbatim in conformance evidence; consult publisher errata or
authority before interpreting the obligation, and do not invent a
project-wide amendment to the standard.

## Concrete pre-v0.9 gates

1. **Node management/MIB is a conformity gap, not an accepted
   non-applicability decision.** Review data-link/encoding/physical
   parameter inventory, `5.2.6`, `5.6.7`, `5.7`, `6.5` and provider interfaces
   before ABI freeze. A vendor-neutral API is preferable *when* it can
   preserve clear parameter units, capabilities, result/error and
   timeout semantics across providers, and be covered by tests. A
   provider-specific implementation is acceptable for **full node**
   conformity only when its required evidence can be composed.
2. **Distributed interrupts remain optional**, but if a concrete node
   advertises support, the complete relevant interrupt/acknowledgement
   behavior must be evidenced. Do not equate omission with a positive
   compliance result for `6.1.3`.
3. **Claim review must be requirement-by-requirement.** Mark
   `Software verified` only with named implementation, exact test,
   environment, boundary and clause. Mark delegated items with
   actual owner and missing/available evidence. Use `not applicable`
   only when the normative condition truly does not apply.
4. **No blanket "ECSS-compliant SpWKit" statement.** Future release
   wording must quote the exact tested software clause subset and
   separately state complete node/provider obligations and test
   coverage. Hardware HIL, software compliance, and E-ST-40/Q-ST-80
   lifecycle/process assurance are separate axes.
5. The v0.8 applicability review (#271) is open until mandatory
   requirements, conditional options, architecture effects and
   evidence gaps have signed-off dispositions. **The earlier
   approval of generic software scope is superseded wherever it
   could be interpreted as waiving a mandatory node-level claim.**

**Evidence boundary:** Source standards review only. No management/MIB
runtime implementation, provider-side conformance test or actual
SpaceWire PHY HIL is claimed here.
