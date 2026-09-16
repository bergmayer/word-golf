#!/usr/bin/env python3
"""Exercise resource generation in temporary directories, preserving shipped maps."""
import plistlib
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class NeighborGeneratorTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="word-golf-generator-")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)

    def test_generator_writes_valid_maps(self):
        resources = self.root / "Packages/WordGolfCore/Sources/WordGolfCore/Resources"
        resources.mkdir(parents=True)
        for mode in ["basic", "advanced"]:
            (resources / f"words_{mode}.txt").write_text("HEAD\nheal\n")
        result = subprocess.run(["swift", str(ROOT / "scripts/generate_neighbors.swift")],
                                cwd=self.root, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        for mode in ["basic", "advanced"]:
            self.assertEqual(plistlib.loads((resources / f"neighbors_{mode}.plist").read_bytes()),
                             {"head": ["heal"], "heal": ["head"]})

    def test_generator_failure_preserves_both_existing_maps(self):
        resources = self.root / "Packages/WordGolfCore/Sources/WordGolfCore/Resources"
        resources.mkdir(parents=True)
        for mode in ["basic", "advanced"]:
            (resources / f"neighbors_{mode}.plist").write_bytes(b"existing map")
        (resources / "words_basic.txt").write_text("head\nheal\n")
        # Missing advanced input must fail before either map is replaced.
        result = subprocess.run(["swift", str(ROOT / "scripts/generate_neighbors.swift")],
                                cwd=self.root, capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Neighbor generation failed", result.stderr)
        for mode in ["basic", "advanced"]:
            self.assertEqual((resources / f"neighbors_{mode}.plist").read_bytes(), b"existing map")


if __name__ == "__main__":
    unittest.main()
