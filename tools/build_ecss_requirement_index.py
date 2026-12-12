#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Index ECSS requirement IDs without copying standards text.

A source locator is not a compliance determination. Requires pdftotext
(Poppler) and two locally supplied PDFs of the inspected 2025 editions.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
import re
import subprocess
from collections import Counter
from pathlib import Path

SPEC = {
    "E": ("ECSS-E-ST-40C", "Rev.1 (30 April 2025)", "ECSS-E-ST-40_086", 783),
    "Q": ("ECSS-Q-ST-80C", "Rev.2 (30 April 2025)", "ECSS-Q-ST-80_072", 347),
}
REQUIREMENT = re.compile(r"\b(ECSS-[EQ]-ST-\d+_\d{7})\b")
CORE_HEADING = re.compile(r"^\s*([5-7](?:\.\d+){1,5})(?:\s+|$)")
ANNEX = re.compile(r"\bAnnex\s+([A-Z])\s*\((normative|informative)\)", re.I)
LETTER = re.compile(r"^\s*([a-z])\.\s*(?:\S|$)")
COLUMNS = ("standard", "edition", "requirement_id", "section", "location",
           "pdf_page", "status")


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def index_pdf(path: Path, family: str) -> list[dict[str, str]]:
    standard, edition, prefix, expected = SPEC[family]
    process = subprocess.run(["pdftotext", "-layout", str(path), "-"],
                             capture_output=True, check=True, text=True)
    result: list[dict[str, str]] = []
    current_heading: str | None = None
    annex: tuple[str, str] | None = None
    ids: set[str] = set()
    for pdf_page, page in enumerate(process.stdout.split("\f"), 1):
        if not page.strip():
            continue
        # The table of contents also references annexes. Only read the
        # page heading and never interpret an early TOC row as an annex.
        title_area = "\n".join(page.splitlines()[:14])
        if pdf_page > 20:
            annex_title = ANNEX.search(title_area)
            if annex_title:
                annex = (annex_title.group(1).upper(),
                         annex_title.group(2).lower())
        lines = page.splitlines()
        for line_no, line in enumerate(lines):
            if annex is None:
                heading = CORE_HEADING.match(line)
                if heading and "....." not in line:
                    current_heading = heading.group(1)
            match = REQUIREMENT.search(line)
            if not match:
                continue
            identifier = match.group(1)
            if not identifier.startswith(prefix):
                raise ValueError(f"{path}: unexpected requirement ID {identifier}")
            if identifier in ids:
                raise ValueError(f"{path}: duplicate requirement ID {identifier}")
            ids.add(identifier)
            if annex is None:
                if current_heading is None:
                    raise ValueError(f"{path}: no clause for {identifier}")
                section = "core"
                location = current_heading
            else:
                section = f"Annex {annex[0]} ({annex[1]})"
                # DRD annex <n> headings belong to each annex-local template,
                # not the main body numbering; do not mislabel as core clauses.
                location = section
            for following in lines[line_no + 1:line_no + 5]:
                if not following.strip():
                    continue
                letter = LETTER.match(following)
                if letter and annex is None:
                    location += letter.group(1)
                break
            result.append(dict(zip(COLUMNS, (standard, edition, identifier,
                                             section, location, str(pdf_page),
                                             "unassessed"))))
    if len(result) != expected:
        raise ValueError(f"{standard}: found {len(result)} identifiers; "
                         f"expected {expected} for the inspected edition")
    return result


def crosscheck_seed(rows: list[dict[str, str]], seed: Path) -> None:
    by_id = {r["requirement_id"]: r for r in rows}
    with seed.open(newline="", encoding="utf-8-sig") as stream:
        for item in csv.DictReader(stream):
            identifier = item["requirement_id"]
            indexed = by_id.get(identifier)
            if indexed is None:
                raise ValueError(f"seed references missing ID {identifier}")
            if indexed["standard"] != item["standard"]:
                raise ValueError(f"seed source mismatch for {identifier}")
            if indexed["location"] != item["clause"]:
                raise ValueError(f"seed clause mismatch for {identifier}: "
                                 f"{item['clause']} vs {indexed['location']}")
            if indexed["pdf_page"] != item["pdf_page"]:
                raise ValueError(f"seed page mismatch for {identifier}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--e-st-40", type=Path, required=True)
    parser.add_argument("--q-st-80", type=Path, required=True)
    parser.add_argument("--csv", type=Path, required=True)
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--seed", type=Path,
                        help="cross-check v0.8 intake references")
    args = parser.parse_args()
    rows = index_pdf(args.e_st_40, "E") + index_pdf(args.q_st_80, "Q")
    if args.seed:
        crosscheck_seed(rows, args.seed)
    args.csv.parent.mkdir(parents=True, exist_ok=True)
    with args.csv.open("w", encoding="utf-8", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=COLUMNS)
        writer.writeheader()
        writer.writerows(rows)
    manifest = {
        "claim": "Unassessed source index; not a compliance determination",
        "generator": "tools/build_ecss_requirement_index.py",
        "source_pdfs": {
            SPEC[key][0]: {"edition": SPEC[key][1], "sha256": sha256(path),
                           "pdf_filename": path.name}
            for key, path in (("E", args.e_st_40), ("Q", args.q_st_80))
        },
        "identifier_counts": dict(Counter(r["standard"] for r in rows)),
        "section_counts": dict(Counter(r["section"] for r in rows)),
    }
    args.manifest.write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n",
                             encoding="utf-8")
    print(f"Indexed {len(rows)} distinct requirement IDs; all unassessed. "
          "No normative requirement prose copied.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
