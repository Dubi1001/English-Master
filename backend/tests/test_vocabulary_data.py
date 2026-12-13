import json
import unittest
from pathlib import Path

DATA_DIR = Path(__file__).resolve().parents[1] / "data"
VALID_TAGS = {"CET4", "CET6", "IELTS", "TOEFL"}
REQUIRED_FIELDS = {
    "id", "word", "phonetic", "part_of_speech",
    "meaning", "example", "exam_tags", "level",
}


class VocabularyDataTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with (DATA_DIR / "vocabulary.json").open(encoding="utf-8") as stream:
            cls.starter_words = json.load(stream)
        with (DATA_DIR / "cet_vocabulary.json").open(encoding="utf-8") as stream:
            cls.cet_words = json.load(stream)

    def test_starter_dataset_is_non_empty_and_complete(self):
        self.assertGreater(len(self.starter_words), 0)
        for index, item in enumerate(self.starter_words):
            with self.subTest(index=index, word=item.get("word")):
                self.assertTrue(REQUIRED_FIELDS.issubset(item))
                for field in REQUIRED_FIELDS - {"exam_tags"}:
                    self.assertIsInstance(item[field], str)
                    self.assertTrue(item[field].strip(), field)
                self.assertIsInstance(item["exam_tags"], list)
                self.assertTrue(item["exam_tags"])

    def test_starter_ids_and_words_are_unique(self):
        ids = [item["id"] for item in self.starter_words]
        words = [item["word"].casefold() for item in self.starter_words]
        self.assertEqual(len(ids), len(set(ids)), "duplicate starter IDs")
        self.assertEqual(len(words), len(set(words)), "duplicate starter words")

    def test_exam_tags_are_supported(self):
        for item in self.starter_words + self.cet_words:
            with self.subTest(word=item["word"]):
                self.assertTrue(set(item["exam_tags"]).issubset(VALID_TAGS))
                self.assertTrue(set(item["exam_tags"]) & VALID_TAGS)

    def test_starter_examples_are_english_sentences(self):
        for item in self.starter_words:
            with self.subTest(word=item["word"]):
                self.assertGreaterEqual(len(item["example"].split()), 3)
                self.assertTrue(item["example"].endswith((".", "!", "?")))

    def test_cet_corpus_has_full_5278_word_list(self):
        self.assertGreaterEqual(len(self.cet_words), 5278)
        upstream_entries = [item for item in self.cet_words
                            if item.get("source") == "exam-data/CETVocabulary"]
        self.assertEqual(len(upstream_entries), 5278)
        self.assertTrue(all(item.get("phonetic") and item.get("meaning")
                            for item in self.cet_words))
        self.assertTrue(all(item.get("exam_tags") for item in self.cet_words))
        ids = [item["id"] for item in self.cet_words]
        self.assertEqual(len(ids), len(set(ids)), "duplicate CET vocabulary IDs")
        word_meanings = [(item["word"].casefold(), item["meaning"].casefold())
                         for item in self.cet_words]
        self.assertEqual(len(word_meanings), len(set(word_meanings)),
                         "duplicate CET word/meaning pairs")

    def test_cet4_and_cet6_tracks_are_populated(self):
        cet4 = [item for item in self.cet_words if "CET4" in item["exam_tags"]]
        cet6 = [item for item in self.cet_words if "CET6" in item["exam_tags"]]
        self.assertGreater(len(cet4), 3000)
        self.assertGreater(len(cet6), 1200)


if __name__ == "__main__":
    unittest.main()
