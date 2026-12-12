# v0.8 SpaceWire interface disposition review

**Status: proposed project-scoping decisions; not approved, implemented or
counted as ECSS compliance evidence.** Parent review: #271. Release target:
v0.8 before the planned v0.9 public C API freeze.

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

## Requirements and provisional decisions

| Subject | ECSS-E-ST-50-12C Rev.1 source clauses | Existing capability / boundary | Proposed v0.8 disposition |
|---|---|---|---|
| Distributed interrupts | `5.6.5.1`–`5.6.5.7`; `6.1.3` | `5.6.5.1a` explicitly allows optional implementation in a node/router. When implemented, two modes and the interrupt/acknowledgement semantics apply, including distinct service primitives. SpWKit implements **none** of those primitives. | **Explicitly unsupported in the generic v0.8 endpoint contract**, not advertised and not marked compliant. Provider/node handling remains its own responsibility; assess future capability-gated API only on demand from an actual supported controller. |
| Node management parameters | `5.6.7a`, referring to `5.5.3`, `5.4.9`, `5.3.8` | A *concrete node* must provide port management parameters across data-link, encoding and physical layers. The generic `spw_port_*` statistics, link state and lifecycle calls are **not** a substitute for that complete parameter set. | **Delegate requirement to the integrating SpaceWire node/provider**. Do not invent a generic register map or claim that SpWKit already implements node management. Revisit when a concrete provider requires standardized access to an agreed subset. |
| SpaceWire management information base | `5.7.2`–`5.7.6`; `6.5.1`–`6.5.2` | The MIB aggregates management parameters and supports SET/GET_PARAMETER services. SpWKit does not expose a complete MIB or these primitives. | **Out of current generic library API**, not claimed. A later optional provider-/system-specific management adapter may expose actual supported parameters. Keep optional RMAP and router configuration outside the core link API. |
| Existing time-code primitive | `5.6.3`, `5.6.4.2`, `6.1.2` | Capability-gated time-code value and endpoint send/receive semantics are implemented/tested; no full master/register/modulo-64 node engine. | **Retain existing seven-row v0.7 software-scope claim only**. Do not broaden to full `5.6.4` or to physical broadcast-code timing. |

### Why these are not automatic v0.8 ABI additions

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

These are **recommendations awaiting project maintainer approval**, not an
ECSS tailoring authority's decision. Before v0.8 is promoted:

1. Record approved/rejected disposition of each of the three optional/delegated
   feature families and a rationale in #271.
2. Identify any real FPGA/controller provider or downstream application that
   **requires** these services in the public C API before v0.9. If one exists,
   specify the narrow type/capability/callback model and its error/timeout and
   ownership contracts, then add backend-equivalence tests before merging.
3. Reconcile this record with the full E-ST-40/Q-ST-80 applicability review
   (including normative DRD annexes). Neither engineering recommendation
   nor approval of a *scope exclusion* proves whole-system ECSS conformity.
4. Preserve the existing `v0.7-r2` SpaceWire claim and do not edit the
   requirement status to `Software verified` without corresponding tested
   implementation and evidence.

**Verification classification:** documentation/source review only. No
hardware, actual link-controller or physical SpaceWire HIL was performed for
these recommendations.
