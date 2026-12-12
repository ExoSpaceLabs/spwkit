# v0.8 SpaceWire interface disposition review

**Status: generic endpoint library scope approved on 12 December 2026,
then QUALIFIED by the maintainer's explicit priority to maximise ECSS
conformance.** Feature omissions are not approved `not applicable`
judgements. This is **not** ECSS compliance evidence, or a full-node/system
conformance statement. The [claim-impact review](v08-ecss-claim-impact.md)
is the controlling record for the effects of optional, mandatory and
delegated requirements. Parent review: #271; v0.8 is the last
intentional pre-v0.9 ABI correction phase.

## Source and architectural boundary

Source: **ECSS-E-ST-50-12C Rev.1, 15 May 2019**, directly inspected Library
PDF (see `/Standards/SOURCES.md`). Its requirements describe concrete
SpaceWire nodes/links/ports and layer-service semantics. **SpWKit is a
portable endpoint/link software API**, not a physical SpaceWire node, router,
controller/PHY or complete node-management engine. A concrete provider
integrating SpWKit into a node owns its respective hardware and node-level
evidence. The v0.7 positive software claim remains the *seven*
`Software verified` rows of
`tests/compliance/ecss-e-st-50-12c-rev1.md` (`v0.7-r2`).

Current C11 ABI:
- `spw_port_send_time_code()` / `spw_port_receive_time_code()` expose
  capability-gated **six-bit time-code** events only.
- `spw_time_code_t.control_flags == 0` is part of the supported profile.
- The public `spw_capability_bits_t` has no distributed-interrupt or MIB
  capability and no matching functions. A future option must not repurpose
  `SPW_CAP_TIME_CODE`, the time-code control field or packet terminators.
- `spw_driver_ops_t` is vendor-neutral and contains no physical MIB
  register map, interrupt register, router configuration or PHY types.

## Requirements and approved scope *subject to ECSS claim-impact review*

| Subject | ECSS-E-ST-50-12C Rev.1 source clauses | Existing capability / boundary | v0.8 disposition and compliance gate |
|---|---|---|---|
| Distributed interrupts | `5.6.5.1`–`5.6.5.7`; `6.1.3` | `5.6.5.1a` explicitly allows optional implementation in a node/router. When implemented, two modes and the interrupt/acknowledgement semantics apply, including distinct service primitives. SpWKit implements **none** of those primitives. | **May remain unsupported** in generic v0.8: `5.6.5.1a` explicitly allows optional implementation. Do not claim the service as conformant. Check actual node's `5.6.5.1b` ignore recommendation; if interrupts are supported, test the full relevant `5.6.5`/`6.1.3` behavior. |
| Node management parameters | `5.6.7a`, referring to `5.5.3`, `5.4.9`, `5.3.8` | A *concrete node* must provide port management parameters across data-link, encoding and physical layers. The generic `spw_port_*` statistics, link state and lifecycle calls are **not** a substitute for that complete parameter set. | **Mandatory for a complete node claim; unresolved gap.** `5.6.7a` cannot be waived through API scoping. Inventory required controls with the provider and assess a portable management service **before v0.9 freeze**; delegated node/provider implementation requires named ownership and test evidence. |
| SpaceWire management information base | `5.7.2`–`5.7.6`; `6.5.1`–`6.5.2` | The MIB aggregates management parameters and supports SET/GET_PARAMETER services. SpWKit does not expose a complete MIB or these primitives. | **Mandatory for a complete node MIB claim; unresolved gap.** `5.7.2` and `5.7.3`–`5.7.6` require capabilities/parameter integration, and `6.5` defines SET/GET service. Evaluate a provider-neutral interface in v0.8 (or explicit provider-owned implementation with end-to-end evidence), not an unconditional future deferral. No positive MIB claim meanwhile. |
| Existing time-code primitive | `5.6.3`, `5.6.4.2`, `6.1.2` | Capability-gated time-code value and endpoint send/receive semantics are implemented/tested; no full master/register/modulo-64 node engine. | **Retain existing seven-row v0.7 software-scope claim only**. Do not broaden to full `5.6.4` or to physical broadcast-code timing. |

### Interface constraints and candidate v0.8 ABI work

- **Unsupported is a defined contract, not implementation**. Adding
  empty structs, API stubs or capability bits without a provider and tests
  would not satisfy `6.1.3` or `6.5`.
- Distributed interrupts introduce event identifiers (five-bit IDs in
  `5.6.5.2`), acknowledgement modes, node/event state, provider TX/RX
  operations, ordering, timeout policy and potentially caller-owned queue
  semantics. These need a separately reviewed contract and positive/negative
  tests. If later adopted, use **new capability-gated service functions** and
  an ABI-reviewed, size/versioned provider extension or interface. Do not
  reinterpret the fixed-size `spw_time_code_t`.
- A management API would have to describe **which layer's** parameters are
  readable, writable and applicable on which actual provider, plus errors,
  capabilities, units and reset semantics. A generic numeric key/value API
  without those contracts is not a suitable v1.0 promise.
- Routing switches, RMAP, PHY electrical behavior and link-controller
  internals remain outside the C11 endpoint runtime boundary. A user of an
  actual SpaceWire *system* still needs the applicable node/provider evidence.

## Review and closure gate

The generic library identity and conditional omission of optional
distributed interrupts are approved. **Node management and MIB exclusions
are not accepted as permanent ECSS non-applicability determinations.**
Their impact on any claimed integrated node is a **high-priority open
architecture/evidence gap**, not merely optional deployment polish.

The remaining gates are:

1. Track all three features in #271 and the
   [claim-impact record](v08-ecss-claim-impact.md), including exact
   applicability conditions and full-node claim effects.
2. **Prioritise mandatory node parameter and MIB design/evidence before
   v0.9.** Assess actual vendor-neutral fields, versioned callbacks,
   required SET/GET semantics, failure/timeout/capability behavior and a
   reference-provider contract test. Implementation may belong to the
   integrating node/provider, but then identify the specific component and
   evidence; generic library scope alone is **not** a waiver.
3. If future hardware/node software actually supports distributed
   interrupts, test the complete interrupt/ack modes and service mapping;
   if unsupported, check the recommended ignore behavior.
4. Reconcile approved generic product identity with full E-ST-40/Q-ST-80
   applicability and customer/mission tailoring. Avoid treating
   unsupported mandatory system requirements as `not applicable`.
5. Preserve the v0.7-r2 seven-row software-only positive claim. No new
   `SPW_CAP_*` bits, functions, MIB register identifiers or DRIVER
   callbacks are in this documentation-only PR.

**Verification classification:** documentation/source review only. No
hardware, actual link-controller or physical SpaceWire HIL was performed for
these recommendations.
