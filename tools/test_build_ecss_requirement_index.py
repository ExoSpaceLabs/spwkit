#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""No-PDF tests for the ECSS requirement-ID indexer."""
import csv
import importlib.util
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SCRIPT = Path(__file__).with_name("build_ecss_requirement_index.py")
spec = importlib.util.spec_from_file_location("build_ecss_requirement_index", SCRIPT)
assert spec and spec.loader
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)


class RequirementIndexTests(unittest.TestCase):
    def index(self, body, expected=1):
        info = ("ECSS-E-ST-40C", "Rev.1 (30 April 2025)", "ECSS-E-ST-40_086", expected)
        with mock.patch.dict(mod.SPEC, {"E": info}):
            with mock.patch.object(
                mod.subprocess, "run",
                return_value=subprocess.CompletedProcess([], 0, stdout=body)
            ) as call:
                result = mod.index_pdf(Path("/not/a/real.pdf"), "E")
                call.assert_called_once()
                self.assertIn("-layout", call.call_args.args[0])
                return result

    def test_core_clause_and_letter(self):
        rows = self.index(
            "5.3.2.1     Software life cycle\n"
            "ECSS-E-ST-40_0860018\n"
            "a. Supplier activity\n"
        )
        self.assertEqual(rows[0]["location"], "5.3.2.1a")
        self.assertEqual(rows[0]["pdf_page"], "1")
        self.assertEqual(rows[0]["status"], "unassessed")

    def test_normative_annex_separate_from_core_clause(self):
        source = ("5.3.2.1   Lifecycle\n"
                  "ECSS-E-ST-40_0860018\n"
                  "a. Core\n" + "\f" * 20 +
                  "Annex B (normative)\n"
                  "ECSS-E-ST-40_0860100\n"
                  "a. DRD content\n")
        rows = self.index(source, expected=2)
        self.assertEqual(rows[1]["section"], "Annex B (normative)")
        self.assertEqual(rows[1]["location"], "Annex B (normative)")
        self.assertEqual(rows[1]["pdf_page"], "21")

    def test_rejects_duplicate_id(self):
        body = ("5.3.2.1 Lifecycle\n"
                "ECSS-E-ST-40_0860018\n"
                "a. First\n"
                "ECSS-E-ST-40_0860018\n")
        with self.assertRaisesRegex(ValueError, "duplicate requirement ID"):
            self.index(body, expected=2)

    def test_rejects_unexpected_family(self):
        with self.assertRaisesRegex(ValueError, "unexpected requirement ID"):
            self.index("5.3.2.1 Lifecycle\nECSS-Q-ST-80_0720001\n")

    def test_rejects_incomplete_edition(self):
        with self.assertRaisesRegex(ValueError, "expected 2"):
            self.index("5.3.2.1 Lifecycle\nECSS-E-ST-40_0860018\n", expected=2)

    def test_crosscheck_existing_seed(self):
        row = dict(zip(mod.COLUMNS, (
            "ECSS-E-ST-40C", "Rev.1 (30 April 2025)", "ECSS-E-ST-40_0860018",
            "core", "5.3.2.1a", "42", "unassessed"
        )))
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "seed.csv"
            with path.open("w", newline="", encoding="utf-8") as file:
                writer = csv.DictWriter(file, fieldnames=(
                    "standard", "clause", "requirement_id", "pdf_page"
                ))
                writer.writeheader()
                writer.writerow(dict(
                    standard=row["standard"], clause=row["location"],
                    requirement_id=row["requirement_id"], pdf_page=row["pdf_page"]
                ))
            mod.crosscheck_seed([row], path)
            altered = path.read_text().replace("5.3.2.1a", "5.3.2.1b")
            path.write_text(altered)
            with self.assertRaisesRegex(ValueError, "seed clause mismatch"):
                mod.crosscheck_seed([row], path)


if __name__ == "__main__":
    unittest.main()
