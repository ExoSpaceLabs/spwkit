# v0.8 ECSS software-engineering and product-assurance intake

**Status:** preliminary, requirement-referenced *tailoring intake*; **not** an ECSS compliance statement, a complete requirement inventory, or a release acceptance record.

**Baseline:** SpWKit `develop` at `93ba97d3d456d0761ae053c9b7ac012b5249c485` (12 December 2026).
Stable `main` remains the immutable v0.7.0 release boundary; post-v0.7 RAW_ETHERNET/VSPW changes are not a released contract.

## Authoritative standards inspected

The following actual Library PDFs were opened and their relevant clauses read, rather than deriving obligations solely from an index:

| Source | Edition | Locally inspected PDF SHA-256 | Relevant scope / tailoring |
|---|---|---|---|
| ECSS-E-ST-40C Rev.1 | 30 April 2025 | `7d1ccf3132b55c457d56b4cc0273b73bd40d8f23f82bba7d26526af273366cea` | `1`, `4.4`, `5.3`–`5.11` |
| ECSS-Q-ST-80C Rev.2 | 30 April 2025 | `20c14200f044b654e74783ad9be2be3724beb1a152df211e3e7f119dbc04ff5a` | `1`, `4.3`, `5.2`, `6.2`, `6.3` |

The exact Library file names and publisher links are recorded in `/Standards/SOURCES.md` in the user's Standards Library. Uploaded ECSS bytes are readable, but **not verified byte-identical to publisher releases** (local/publisher MD5 discrepancy documented there). The SHA-256 values above identify the inspected uploads only, not provenance or publisher authenticity.

**Tailoring boundary:** E-ST-40 clause 1 concerns product software within a space-project product tree and tailoring; Q-ST-80 clause 1 addresses space-system software and relevant non-deliverable supporting software. SpWKit is a reusable, open-source C11 endpoint/link toolkit intended for multiple possible missions and systems, not itself a contracted flight-software delivery or a certified node. Project contract, software criticality, security sensitivity, customer/supplier roles, platform and deployment decide which requirements apply. E-ST-40 clause 4.4 and Q-ST-80 clause 4.3 call for tailoring; applicability cannot be inferred merely from a GitHub CI PASS.

The maintainer approved the [generic reusable-library product profile](v08-assurance-tailoring-profile.md) on 12 December 2026. **Mission/project criticality, security sensitivity, customer roles and the full ECSS applicability matrix remain undetermined.** This project decision does not constitute a customer-sanctioned ECSS tailoring.

## Source completeness boundary and annex DRDs

A reproducible source-ID indexer is provided in
`tools/build_ecss_requirement_index.py` with hardware-free synthetic fixture
tests. On the two directly inspected Library PDFs, it extracted **1,130 unique
requirement identifiers** without copying normative requirement prose:

| Inspected source | Main-body IDs | Normative annex/DRD IDs | Total IDs |
|---|---:|---:|---:|
| ECSS-E-ST-40C Rev.1 | 278 | 505 | **783** |
| ECSS-Q-ST-80C Rev.2 | 296 | 51 | **347** |
| **Combined** | **574** | **556** | **1,130** |

**These counts are document-index completeness evidence, not 1,130
independently applicable SpWKit requirements.** Most E-ST-40 appendix IDs
belong to document-requirements-definition (DRD) templates. The applicability
of each DRD/output depends on the chosen lifecycle and contractual tailoring.
The first 20-row CSV is a manually assessed *candidate subset*, and none of
its rows is promoted to a positive conformance claim.

To rebuild the full source-location index **locally**, supply the user-owned
PDF files from the exact editions. The standard PDFs remain outside the
SpWKit repository:

```bash
python3 tools/build_ecss_requirement_index.py \
  --e-st-40 "/path/to/ECSS-E-ST-40C-Rev.1.pdf" \
  --q-st-80 "/path/to/ECSS-Q-ST-80C-Rev.2.pdf" \
  --seed tests/compliance/v08-assurance-intake.csv \
  --csv build/assurance/v08-ecss-source-id-index.csv \
  --manifest build/assurance/v08-ecss-source-id-manifest.json
```

The generated `status=unassessed` rows contain **identifier, body/annex
location, PDF page and source edition only**. They are source locators, not
requirement statements, compliance decisions or evidence claims. The manifest
records the input PDFs' SHA-256 so the index can be reproduced without
assuming publisher byte identity. The script checks exact ID counts for
the **locally inspected PDFs** and cross-checks the 20 seed identifiers and
clause/page citations.

Completing the normative audit in #271 requires reviewing the whole
**main body plus normative DRD annexes**, not merely E-ST-40 clause 5
and Q-ST-80 clauses 5 and 6. For every applicable item the project must
record tailored rationale, owner, acceptable evidence and verifier. An
informative annex is not promoted to a normative obligation.

## Initial candidate obligation inventory

`tests/compliance/v08-assurance-intake.csv` is a machine-readable **20-row seed** covering E-ST-40 and Q-ST-80 requirements with clause, requirement identifier, inspected PDF page, provisional role, preliminary evidence pointers, potential API impact, and open decision.

- Every row is `review-required`. **No row means `Software verified`, `Compliant`, or `Not applicable`.**
- `existing_evidence` lists *possible sources to assess*, not completed compliance evidence. CI, README text, hardware benchmarks, and issue history do not establish normative process compliance on their own.
- This is not the complete requirement-by-requirement matrix required by E-ST-40 **5.3.9.1a** (`ECSS-E-ST-40_0860051`) and **5.3.9.2a**. The complete clause 5 audit and output-location references remain open.
- Requirement IDs, clause and PDF page identify the particular normative provisions inspected; project-scope choices, status fields, action owners and deadlines are **SpWKit policy**, not ECSS requirements.
- The script `tools/check_v08_assurance_intake.py` validates register structure and pointers. A passing schema check is **not** a standards-compliance check.

### Early API-impact findings

| Subject | Requirement examples (exact editions above) | Decision needed before v0.9 ABI freeze |
|---|---|---|
| Requirements and interfaces | E-ST-40 `5.3.7.1a`, `5.4.2.1a`, `5.4.3.1a` | Trace requirement IDs to C ABI, DRIVER callbacks, backend capabilities and relevant contract tests; assess whether versioned structures need extension while pre-1 changes are allowed. |
| Software test/validation boundaries | E-ST-40 `5.6.2.1a`, `5.8.2.1a`; Q-ST-80 `6.2.6.1a`, `6.3.5.1a`–`6.3.5.2a` | Distinguish requirements verification, software validation, host tests, MCU DMA validation and real SpaceWire PHY HIL; define coverage obligations only after criticality/sensitivity tailoring. |
| Build and release reconstruction | E-ST-40 `5.5.3.1a`, `5.7.2.1a`; Q-ST-80 `6.2.4.2a`, `6.3.6.3a` | Map immutable tags, dependency pins, build inputs, installed consumer checks and regenerated artifacts to a reproducible release acceptance record. |
| Assurance, anomaly and security | E-ST-40 `5.3.2.1a`, `5.10.2.1a`; Q-ST-80 `5.2.5.1a`, `6.2.9.1a`, `6.3.4.1a`, `6.3.4.6a` | Approve process roles, anomaly closure, coding/static analysis policy and a scoped security assurance plan; investigate open gaps rather than treating passing workflows as a substitute. |
| Customer-specific obligations | Q-ST-80 `6.3.6.1a`, `6.3.5.2a` | Identify contractually responsible customer/supplier roles; do not manufacture a customer sign-off or project criticality for a generic public repository. |

The [v0.8 interface-disposition review](v08-spacewire-interface-dispositions.md)
separately examines ECSS-E-ST-50-12C Rev.1 `5.6.5/6.1.3` distributed
interrupts, `5.6.7` node-management parameters and `5.7/6.5` MIB.
The maintainer **approved the generic library product identity and then
qualified excluded-feature decisions** in favour of maximum ECSS conformance.
The [claim-impact record](v08-ecss-claim-impact.md) explicitly distinguishes
optional distributed interrupts from mandatory concrete-node management and
MIB obligations. Those gaps **must not be marked `not applicable`** for a
complete node. This introduces no new implementation, positive software claim
or customer-specific tailoring.

### SpaceWire scope remains separate

The positive seven-row `v0.7-r2` software claim in `tests/compliance/ecss-e-st-50-12c-rev1.md` remains unchanged. This intake **does not extend** the ECSS-E-ST-50-12C Rev.1 SpaceWire conformance claim. PHY, LVDS, Data-Strobe, link-engine flow control, full node time-code behavior and controller/link evidence remain hardware/provider-owned. Simulator/RAW Ethernet/STM32 MAC measurements are not physical SpaceWire HIL.

## v0.8 closure sequence

1. **Maintain approved generic product scope and resolve project-specific tailoring separately.** The reusable-library identity is approved in the tailoring profile; a mission/customer authority, criticality classification, security sensitivity and contract deliverables remain unknown. Unknown is not equivalent to not-applicable.
2. **Expand the register across the applicable main-body clauses and normative DRD annexes.** For each E-ST-40 and Q-ST-80 provision, include precise sub-requirement, applicability decision, rationale, expected-output location, owner, verification method and evidence revision. Review the clauses outside the seed, annexes and cross-standard dependencies as appropriate.
3. **Close claim-impact and mandatory-node interface risks before v0.9.** Distributed-interrupt support is optional, but node-management and MIB obligations are mandatory for a complete node. Decide whether a portable, capability-gated management extension is implementable and independently testable, or identify concrete provider implementation/evidence. If neither exists, prohibit a broad node claim. Avoid forcing router and full PHY behavior into the generic endpoint library.
4. **Create product-assurance controls based on tailoring.** Formalize coding/analysis rules, tests and accepted metrics, problem/nonconformance management, security assumptions, dependencies and rebuild evidence. Separate requirements from recommendations and check toolchain/runner results as evidence actually obtained.
5. **Lock v0.8 release evidence.** Retain candidate SHA, accepted source/ABI changes, CI gates, relevant board and software-network evidence, reproducible artifacts, baseline matched benchmarks, residual issues and a signed-off applicability record. A passing standalone inventory validator is insufficient.

## Live blockers and non-blockers (12 December 2026)

- **Open architectural gate:** pre-v0.9 public-interface decisions and the full E-ST-40/Q-ST-80 applicability matrix are not complete. This is v0.8 work, not a reason to claim compliance prematurely.
- **Open campaign:** #264 / draft PR #265 contains unreleased end-to-end benchmark tooling, and draft PR #269 contains host-only RX burst attribution. Decide the scope of integration separately from issue #266; no automatic merge from a diagnostic branch into the release line.
- **Isolated performance issue:** #266 (PC↔STM32 burst-sensitive receive timing) remains open. Pi↔STM32 and deliberately paced PC↔STM32 400 MHz/4 MiB tests verify correct data with zero retries under their recorded conditions; this is not evidence that the DMA loss mechanism is resolved.
- **Repository administration:** #216 requires GitHub branch/ruleset protection on `main` and `develop`. CI and workflow policy cannot block an unprotected direct push.
- **Hardware boundary:** physical ECSS SpaceWire controller/PHY HIL is not part of this software-only intake and cannot be inferred from DAS Ethernet HIL.

**Exit criterion for this intake:** completeness of applicable normative requirement inventory, documented and approved tailoring (including open customer/mission decisions), evidence mapping, API-impact disposition and release-candidate checks. This file is only the first controlled input.
