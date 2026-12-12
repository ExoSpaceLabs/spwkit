#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Negative and positive checks for the non-claiming ECSS intake validator."""
from __future__ import annotations

import csv
import importlib.util
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("check_v08_assurance_intake.py")
spec = importlib.util.spec_from_file_location("check_intake", SCRIPT)
assert spec and spec.loader
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)


class IntakeTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / "docs").mkdir()
        (self.root / "docs/base.md").write_text("candidate only", encoding="utf-8")
        self.path = self.root / "intake.csv"
        self.rows = [
            dict(zip(mod.FIELDS, (
                "ECSS-E-ST-40C", "Rev.1 (30 April 2025)", "5.3.9.1a",
                "ECSS-E-ST-40_0860051", "52", "supplier",
                "review-required", "no", "docs/base.md", "review applicability"
            ))),
            dict(zip(mod.FIELDS, (
                "ECSS-Q-ST-80C", "Rev.2 (30 April 2025)", "6.3.5.1a",
                "ECSS-Q-ST-80_0720176", "66", "supplier",
                "review-required", "no", "docs/base.md", "review test levels"
            ))),
        ]

    def check(self):
        with self.path.open("w", newline="", encoding="utf-8") as file:
            writer = csv.DictWriter(file, fieldnames=mod.FIELDS)
            writer.writeheader()
            writer.writerows(self.rows)
        return mod.validate_inventory(self.path, self.root)

    def test_valid_unassessed_seed(self):
        self.assertEqual(self.check(), [])

    def test_rejects_compliance_promotion_without_review(self):
        self.rows[0]["disposition"] = "compliant"
        self.assertTrue(any("review-required" in x for x in self.check()))

    def test_rejects_duplicate_clause(self):
        self.rows.append(dict(self.rows[0]))
        self.assertTrue(any("duplicate" in x for x in self.check()))

    def test_rejects_unverified_edition(self):
        self.rows[1]["edition"] = "Rev.1 (15 February 2017)"
        self.assertTrue(any("wrong edition" in x for x in self.check()))

    def test_rejects_missing_or_escaping_evidence(self):
        self.rows[1]["existing_evidence"] = "../outside.md"
        self.assertTrue(any("invalid or missing" in x for x in self.check()))
        self.rows[1]["existing_evidence"] = "docs/missing.md"
        self.assertTrue(any("invalid or missing" in x for x in self.check()))

    def test_rejects_bad_normative_id(self):
        self.rows[0]["requirement_id"] = "ECSS-Q-ST-80_0720176"
        self.assertTrue(any("normative requirement identifier" in x
                            for x in self.check()))

    def test_rejects_empty_source_family(self):
        self.rows.pop()
        self.assertTrue(any("missing intake rows" in x for x in self.check()))

    def test_rejects_bad_csv_schema(self):
        self.path.write_text("standard,edition\n", encoding="utf-8")
        self.assertTrue(any("wrong CSV fields" in x
                            for x in mod.validate_inventory(self.path, self.root)))

    def test_repo_inventory_is_structurally_valid(self):
        repo_root = SCRIPT.resolve().parents[1]
        repo_input = repo_root / "tests/compliance/v08-assurance-intake.csv"
        self.assertEqual(mod.validate_inventory(repo_input, repo_root), [])


if __name__ == "__main__":
    unittest.main()
