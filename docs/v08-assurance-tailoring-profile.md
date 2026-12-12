# v0.8 assurance tailoring profile: reusable-library baseline

**Status:** approved **product identity and generic API support scope**,
not ECSS contractual tailoring or a compliance verdict.

**Decision:** 12 December 2026, SpWKit maintainer. Parent: #271.
This profile applies to the candidate `develop` software, not the
immutable `main`/v0.7.0 release.

## Applicable product identity

SpWKit is an open-source **reusable C11 SpaceWire-facing endpoint/link
software library**, with an optional header-only C++17 forwarding layer.
Hosted virtual transports and the vendor-neutral DRIVER binding are
implementation alternatives beneath one public API. The project is
**not** itself a complete spacecraft, a mission-specific flight-software
delivery, a physical SpaceWire controller/PHY, a router, a network-management
application or a contracted acceptance-test campaign.

This is the approved generic product boundary. A downstream program can
incorporate SpWKit into flight software, but must independently allocate and
verify the applicable ECSS requirements and accept its own delivery,
criticality, security and hardware-provider obligations.

## Standards and tailoring authority

- **ECSS-E-ST-40C Rev.1 (30 April 2025)**, clause **4.4**, describes
  project selection and tailoring drivers including criticality,
  security/sensitivity, software/deployment constraints and product quality
  objectives; its Annex R addresses criticality-related tailoring.
- **ECSS-Q-ST-80C Rev.2 (30 April 2025)**, clause **4.3**, describes
  matching drivers and its Annex D addresses criticality-related tailoring.
- **ECSS-S-ST-00** governs selection and tailoring of applicable ECSS
  standards, as referenced by both editions. This project has not yet
  performed a contract-specific ECSS-S-ST-00 tailoring process.

The maintainer is the **SpWKit generic product-scope decision owner**.
The maintainer's approval does **not** substitute for a mission customer's
tailoring authority. No customer-specific requirements, flight criticality
classification or security sensitivity has been supplied or approved.

## Explicit unknowns and inherited obligations

| Tailoring dimension | Generic SpWKit profile | Closure owner / next event |
|---|---|---|
| Product category | Reusable endpoint/link software library (approved project scope) | SpWKit maintainer; recorded here |
| Mission and flight criticality | **Undetermined**, varies by integrator and system use | Integrating mission/customer |
| Security sensitivity | **Undetermined**, varies by operational environment | Integrating mission/customer |
| Customer/supplier responsibilities | Public project maintainer; **no ECSS contractual customer has been specified** | Mission contract owner if supplied |
| Physical SpaceWire layer | Not implemented in generic SpWKit; delegated to concrete hardware provider | Hardware/provider team |
| Distributed interrupts | Optional node/router feature (ECSS-E-ST-50-12C Rev.1 `5.6.5.1a`); unsupported by generic SpWKit; no service claim | Approved generic omission **conditional** on actual node behavior |
| Node management | Node must expose required port management (`5.6.7a`); **implementation/evidence gap** for complete-node claim | Integrating node/provider; pre-v0.9 software/API review |
| MIB SET/GET_PARAMETER | `5.7/6.5` requirements are **mandatory at complete-node level**; current implementation and provider evidence unverified | Integrating node/provider; high-priority pre-v0.9 architecture and evidence gate |
| Source integrity | Local standard PDFs readable; publisher checksum/byte identity not verified | Standards custodian |
| Full E-ST-40/Q-ST-80 applicability | **Unreviewed/incomplete**; indexed source IDs are not decisions | v0.8 assurance audit #271 |
| Release performance anomaly | PC↔STM32 burst sensitivity isolated; mechanism not confirmed | Issue #266, separate from normative compliance |

## Default project engineering controls (not ECSS claims)

For software changes made within this generic repository, retain issue/PR
change traceability, exact immutable revision evidence, portability and
backend-contract validation, ability to build the freestanding C path, unit
and negative tests, relevant host/integration/MCU tests, ABI review, and
reproducible release inputs. These are **SpWKit engineering policies** and
must not be described as proof that all E-ST-40 or Q-ST-80 clauses have
been satisfied.

A reusable software library may offer evidence that mission integrators
reuse. It does not automatically inherit qualification, certification,
mission validation, hardware conformance or contractual approval from
hosted CI and unit tests.

## Requirement review procedure

1. Use the directly inspected E-ST-40/Q-ST-80 editions and their associated
   source-ID inventory to identify all normative main-body clauses and
   applicable normative annex/DRD obligations. Do not copy entire standard
   prose into this repository.
2. For each candidate obligation, record its **full source identifier and
   edition**, applicability `applicable`, `delegated`, `not-applicable`
   or `decision-pending`, the *why*, required work product, owner, test/
   review method, actual evidence location and residual defect.
3. Do not infer not-applicability solely from the absence of an API feature.
   For an *integrated SpaceWire node* the node-/provider-level obligations
   still apply; the generic library may simply be the wrong owner.
4. Distinguish requirements that might alter the C11 ABI before the v0.9
   freeze from process/assurance evidence that can be hardened during v0.9.
5. Review the final matrix, deviations and evidence at the v0.8 release
   candidate; record the approved maintainer-scope decisions separately
   from any customer/mission tailoring sign-off.

See [the 20-row initial evidence-intake seed](../tests/compliance/v08-assurance-intake.csv),
[the full source-ID index procedure](assurance-intake-v0.8.md)
and [approved endpoint interface boundary](v08-spacewire-interface-dispositions.md).

**Status is intentionally conservative:** optional unsupported distributed
interrupts do not invalidate the *seven-row software subset* claim, whereas
mandatory management/MIB requirements remain open and **block any broader
complete-node claim** until implementation and proof. This profile does not
make a customer tailoring decision or a new positive software claim. See
[claim-impact assessment](v08-ecss-claim-impact.md).
