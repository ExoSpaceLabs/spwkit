#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Structural checks only: this intake NEVER certifies ECSS compliance."""
from __future__ import annotations

import csv
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT = ROOT / "tests/compliance/v08-assurance-intake.csv"
FIELDS = (
    "standard", "edition", "clause", "requirement_id", "pdf_page",
    "role", "disposition", "api_impact", "existing_evidence",
    "open_decision",
)
SOURCES = {
    "ECSS-E-ST-40C": ("Rev.1 (30 April 2025)", "ECSS-E-ST-40_086", 253),
    "ECSS-Q-ST-80C": ("Rev.2 (30 April 2025)", "ECSS-Q-ST-80_072", 132),
}
CLAUSE = re.compile(r"^[0-9]+(?:\.[0-9]+){2,3}[a-z]$")
IDENTIFIER = re.compile(r"^ECSS-[EQ]-ST-[0-9]+_[0-9]{7}$")


def validate_inventory(path: Path, repository_root: Path) -> list[str]:
    errors: list[str] = []
    seen: set[tuple[str, str]] = set()
    counts = {name: 0 for name in SOURCES}
    with path.open(newline="", encoding="utf-8-sig") as source:
        reader = csv.DictReader(source)
        if tuple(reader.fieldnames or ()) != FIELDS:
            return [f"wrong CSV fields: expected {FIELDS}"]
        for line, row in enumerate(reader, 2):
            prefix = f"{path.name}:{line}"
            if None in row or not all(row.get(field) is not None for field in FIELDS):
                errors.append(f"{prefix}: malformed CSV row")
                continue
            standard = row["standard"].strip()
            source_spec = SOURCES.get(standard)
            if source_spec is None:
                errors.append(f"{prefix}: unrecognized source edition {standard!r}")
                continue
            edition, id_prefix, max_page = source_spec
            counts[standard] += 1
            if row["edition"].strip() != edition:
                errors.append(f"{prefix}: wrong edition for {standard}")
            if row["disposition"] != "review-required":
                errors.append(f"{prefix}: intake must remain review-required; "
                              "use a reviewed compliance matrix for decisions")
            if row["api_impact"] not in ("yes", "no", "unknown"):
                errors.append(f"{prefix}: invalid api_impact")
            if not row["role"].strip() or not row["open_decision"].strip():
                errors.append(f"{prefix}: role and unresolved decision are required")
            clause = row["clause"].strip()
            identifier = row["requirement_id"].strip()
            if CLAUSE.fullmatch(clause) is None:
                errors.append(f"{prefix}: malformed subclause {clause!r}")
            if not IDENTIFIER.fullmatch(identifier) or not identifier.startswith(id_prefix):
                errors.append(f"{prefix}: invalid normative requirement identifier")
            key = (standard, clause)
            if key in seen:
                errors.append(f"{prefix}: duplicate source/subclause {key}")
            seen.add(key)
            try:
                page = int(row["pdf_page"])
                if not 1 <= page <= max_page:
                    raise ValueError()
            except ValueError:
                errors.append(f"{prefix}: invalid PDF page")
            for reference in row["existing_evidence"].split(";"):
                reference = reference.strip()
                if not reference:
                    continue
                path_ref = Path(reference)
                if (path_ref.is_absolute() or ".." in path_ref.parts or
                        not (repository_root / path_ref).is_file()):
                    errors.append(f"{prefix}: invalid or missing candidate evidence {reference}")
    for source, count in counts.items():
        if count == 0:
            errors.append(f"missing intake rows from {source}")
    return errors


def main() -> int:
    path = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT
    try:
        problems = validate_inventory(path, ROOT)
    except OSError as exc:
        print(f"intake not readable: {exc}", file=sys.stderr)
        return 1
    if problems:
        print("\n".join(problems), file=sys.stderr)
        return 1
    print("v0.8 assurance intake: STRUCTURAL PASS only (not ECSS compliance)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
