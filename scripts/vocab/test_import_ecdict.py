import contextlib
import csv
import hashlib
import io
import json
import tempfile
import unittest
from pathlib import Path

import import_ecdict as importer


class ImporterTestCase(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.commit = "0123456789abcdef0123456789abcdef01234567"
        self.license = self.root / "LICENSE"
        self.license.write_bytes(b"MIT test license\n")
        self.ground_truth = self.root / "ground-truth.json"
        self.ground_truth.write_text('{"images":[{"lines":[{"text":""}]}]}', encoding="utf-8")
        self.lemma = self.root / "lemma.en.txt"
        self.lemma.write_text("", encoding="utf-8")
        self.ecdict = self.root / "ecdict.csv"
        self.mini = self.root / "ecdict.mini.csv"

    def tearDown(self):
        self.temporary.cleanup()

    def write_csv(self, path, rows):
        with path.open("w", encoding="utf-8", newline="") as handle:
            writer = csv.DictWriter(handle, fieldnames=importer.CSV_FIELDS, lineterminator="\n")
            writer.writeheader()
            for row in rows:
                writer.writerow({field: row.get(field, "") for field in importer.CSV_FIELDS})

    def prepare(self, rows, lemma_text=""):
        self.write_csv(self.ecdict, rows)
        self.write_csv(self.mini, rows[:1])
        self.lemma.write_text(lemma_text, encoding="utf-8")

    def run_import(self, output="out", **kwargs):
        return importer.run_import(
            self.ecdict, self.lemma, self.mini, self.license, self.ground_truth,
            self.root / output, self.commit, require_full_basic=False, **kwargs
        )

    def load(self, name, output="out"):
        return json.loads((self.root / output / name).read_text(encoding="utf-8"))

    def test_field_mapping_order_deduplication_and_provenance(self):
        self.prepare([{
            "word": "Alpha", "phonetic": "phonetic-1", "pos": "n.",
            "definition": "first\\nfirst\nsecond", "translation": "甲\\n甲\n乙",
            "frq": "1", "tag": "c2",
        }])
        self.run_import(basic_limit=1)
        entry = self.load("dictionary.json")["alpha"]
        self.assertEqual(entry["lemma"], "alpha")
        self.assertEqual(entry["phonetic"], "phonetic-1")
        self.assertEqual(entry["partOfSpeech"], "n.")
        self.assertEqual(entry["englishMeanings"], ["first", "second"])
        self.assertEqual(entry["chineseMeanings"], ["甲", "乙"])
        # The quoted definition contains one real newline, so the record ends on physical line 4.
        self.assertEqual(entry["source"], {"file": "ecdict.csv", "line": 4})
        self.assertEqual(self.load("bands.json")["c2"], [])  # basic wins

    def test_basic_uses_frequency_then_lexical_order_and_filters_words(self):
        self.prepare([
            {"word": "zulu", "frq": "1"},
            {"word": "beta", "frq": "2"},
            {"word": "alpha", "frq": "1"},
            {"word": "zero", "frq": "0"},
            {"word": "hy-phen", "frq": "1"},
            {"word": "number1", "frq": "1"},
        ])
        self.run_import(basic_limit=2)
        self.assertEqual((self.root / "out/basic.txt").read_text(encoding="utf-8"), "alpha\nzulu\n")
        self.assertEqual(self.load("manifest.json")["counts"]["basic"], 2)

    def test_band_priority_and_explicit_c2_membership(self):
        self.prepare([
            {"word": "base", "frq": "1", "tag": "cet4"},
            {"word": "multi", "frq": "0", "tag": "ielts cet6"},
            {"word": "four", "frq": "0", "tag": "cet6 cet4"},
            {"word": "advanced", "frq": "0", "tag": "c2"},
            {"word": "rare", "frq": "999"},
        ])
        self.run_import(basic_limit=1)
        bands = self.load("bands.json")
        self.assertEqual(bands["cet4"], ["four"])
        self.assertEqual(bands["cet6"], ["multi"])
        self.assertEqual(bands["ielts"], [])
        self.assertEqual(bands["c2"], ["advanced"])
        self.assertNotIn("rare", self.load("dictionary.json"))

    def test_c2_is_empty_without_an_explicit_source_tag(self):
        self.prepare([{"word": "rare", "frq": "1"}])
        self.run_import(basic_limit=1)
        self.assertEqual(self.load("bands.json")["c2"], [])

    def test_missing_fields_stay_empty(self):
        self.prepare([{"word": "alpha", "frq": "1"}])
        self.run_import(basic_limit=1)
        entry = self.load("dictionary.json")["alpha"]
        self.assertEqual(entry["phonetic"], "")
        self.assertEqual(entry["partOfSpeech"], "")
        self.assertEqual(entry["chineseMeanings"], [])
        self.assertEqual(entry["englishMeanings"], [])

    def test_duplicate_conflict_reports_both_source_lines(self):
        self.prepare([
            {"word": "Alpha", "frq": "1", "translation": "one"},
            {"word": "alpha", "frq": "1", "translation": "two"},
        ])
        with self.assertRaisesRegex(importer.ImportFailure, r"lines 2, 3"):
            self.run_import(basic_limit=1)

    def test_source_abbreviation_does_not_conflict_with_base_word(self):
        self.prepare([
            {"word": "a", "frq": "1", "tag": "cet4", "translation": "base"},
            {"word": "a.", "frq": "0", "tag": "cet4", "translation": "abbreviation"},
        ])
        self.run_import(basic_limit=1)
        dictionary = self.load("dictionary.json")
        self.assertEqual(set(dictionary), {"a", "a."})
        self.assertEqual(dictionary["a"]["chineseMeanings"], ["base"])
        self.assertEqual(dictionary["a."]["chineseMeanings"], ["abbreviation"])

    def test_size_limit_fails_at_exact_total_without_a_manifest(self):
        self.prepare([{"word": "alpha", "frq": "1"}])
        manifest = self.run_import(basic_limit=1)
        with self.assertRaises(importer.ImportSizeFailure):
            self.run_import(output="too-large", basic_limit=1, size_limit=manifest["totalBytes"])
        self.assertFalse((self.root / "too-large/manifest.json").exists())

    def test_cli_returns_nonzero_for_oversized_output(self):
        self.prepare([{"word": "alpha", "frq": "1"}])
        arguments = [
            "--ecdict", str(self.ecdict), "--lemma", str(self.lemma),
            "--mini", str(self.mini), "--license", str(self.license),
            "--ground-truth", str(self.ground_truth), "--output", str(self.root / "cli-out"),
            "--commit", self.commit,
        ]
        # The CLI always requires 2,800 basic words, so patch only that test-independent guard.
        original = importer.BASIC_LIMIT
        importer.BASIC_LIMIT = 1
        try:
            with contextlib.redirect_stderr(io.StringIO()) as stderr:
                status = importer.main(arguments, size_limit=1)
        finally:
            importer.BASIC_LIMIT = original
        self.assertNotEqual(status, 0)
        self.assertIn("bytes", stderr.getvalue())
        self.assertFalse((self.root / "cli-out/manifest.json").exists())

    def test_repeated_import_is_byte_identical(self):
        self.prepare([
            {"word": "alpha", "frq": "1", "tag": "cet4"},
            {"word": "play", "frq": "2"},
        ], "play/1 -> played\n")
        first = self.run_import("first", basic_limit=2)
        second = self.run_import("second", basic_limit=2)
        self.assertEqual(first, second)
        for name in ("basic.txt", "bands.json", "lemmas.json", "dictionary.json", "manifest.json", "LICENSE-ECDICT"):
            first_data = (self.root / "first" / name).read_bytes()
            second_data = (self.root / "second" / name).read_bytes()
            self.assertEqual(hashlib.sha256(first_data).hexdigest(), hashlib.sha256(second_data).hexdigest())
        self.assertEqual(self.load("lemmas.json", "first")["played"]["lemma"], "play")

    def test_ambiguous_lemma_mapping_is_not_guessed(self):
        self.prepare([{"word": "saw", "frq": "1"}], "see/1 -> saw\ncut/2 -> saw\n")
        self.run_import(basic_limit=1)
        self.assertNotIn("saw", self.load("lemmas.json"))
        self.assertEqual(self.load("manifest.json")["counts"]["ambiguousLemmaVariantsSkipped"], 1)

    def test_mini_fixture_matches_real_source_lines(self):
        repository = Path(__file__).resolve().parents[2]
        fixture_dir = repository / "Tests/WordPickCoreTests/Fixtures"
        mini_path = fixture_dir / "ecdict.mini.csv"
        fixture = json.loads((fixture_dir / "dictionary-fixture.json").read_text(encoding="utf-8"))
        expected_lines = {"inconsequence": 26, "inconsequent": 27, "nite": 28}
        handle, reader = importer.open_csv(mini_path)
        with handle:
            source = {
                importer.normalize_source_word(row["word"]): (row, reader.line_num)
                for row in reader
                if importer.normalize_source_word(row["word"]) in expected_lines
            }
        self.assertEqual(set(fixture), set(expected_lines))
        for word, line in expected_lines.items():
            row, source_line = source[word]
            self.assertEqual(source_line, line)
            expected = importer.dictionary_entry(word, {"row": row, "line": line}, "ecdict.mini.csv")
            self.assertEqual(fixture[word], expected)


if __name__ == "__main__":
    unittest.main()
