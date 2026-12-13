import json
import unittest
from pathlib import Path

DATA = Path(__file__).resolve().parents[1] / "data" / "vocabulary.json"
VALID_TAGS = {"CET4", "CET6", "IELTS", "TOEFL"}
REQUIRED_FIELDS = {
    "id", "word", "phonetic", "part_of_speech",
    "meaning", "example", "exam_tags", "level",
}


class VocabularyDataTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with DATA.open(encoding="utf-8") as stream:
            cls.words = json.load(stream)

    def test_dataset_is_non_empty(self):
        self.assertGreater(len(self.words), 0)

    def test_every_entry_has_required_non_empty_fields(self):
        for index, item in enumerate(self.words):
            with self.subTest(index=index, word=item.get("word")):
                self.assertTrue(REQUIRED_FIELDS.issubset(item))
                for field in REQUIRED_FIELDS - {"exam_tags"}:
                    self.assertIsInstance(item[field], str)
                    self.assertTrue(item[field].strip(), field)
                self.assertIsInstance(item["exam_tags"], list)
                self.assertTrue(item["exam_tags"])

    def test_ids_and_words_are_unique(self):
        ids = [item["id"] for item in self.words]
        words = [item["word"].casefold() for item in self.words]
        self.assertEqual(len(ids), len(set(ids)), "duplicate vocabulary IDs")
        self.assertEqual(len(words), len(set(words)), "duplicate vocabulary words")

    def test_exam_tags_are_supported(self):
        for item in self.words:
            with self.subTest(word=item["word"]):
                self.assertTrue(set(item["exam_tags"]).issubset(VALID_TAGS))
                self.assertTrue(set(item["exam_tags"]) & VALID_TAGS)

    def test_examples_are_english_sentences(self):
        for item in self.words:
            with self.subTest(word=item["word"]):
                self.assertGreaterEqual(len(item["example"].split()), 3)
                self.assertTrue(item["example"].endswith((".", "!", "?")))


if __name__ == "__main__":
    unittest.main()
