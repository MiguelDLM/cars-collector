#!/usr/bin/env python3
"""Tests for the release classifier and the version bump.

This is the piece that decides what number goes on an artefact people install,
so it is worth pinning. The two failures that matter are opposite: shipping a
changed app under an unchanged version, and cutting a new app version because
somebody fixed a car's release year.

    python3 -m unittest discover -s tools -p 'test_*.py'
"""
import tempfile
import unittest
from pathlib import Path

from release_version import (
    classify,
    level_from_messages,
    next_version,
    read_version,
    write_version,
)


class Classify(unittest.TestCase):
    def test_a_rebuilt_catalog_is_a_data_change(self):
        self.assertEqual(
            classify(['assets/data/catalog.json', 'assets/data/details.json']),
            'data')

    def test_replaced_photographs_are_a_data_change(self):
        self.assertEqual(
            classify(['assets/photos/contrib_mini_2022_30.webp',
                      'tools/source/contributed.json']),
            'data')

    def test_pipeline_changes_are_data_changes(self):
        self.assertEqual(classify(['tools/clean_catalog.py']), 'data')

    def test_dart_is_an_app_change(self):
        self.assertEqual(classify(['lib/ui/screens/catalog_screen.dart']),
                         'app')

    def test_app_wins_over_data_in_a_mixed_push(self):
        self.assertEqual(
            classify(['assets/data/catalog.json', 'lib/main.dart']), 'app')

    def test_docs_and_tests_cut_no_release(self):
        self.assertEqual(
            classify(['README.md', 'docs/schema.md', 'test/catalog_test.dart',
                      '.github/workflows/release.yml']),
            'none')

    def test_an_unknown_path_is_treated_as_an_app_change(self):
        # Better a needless bump than a changed app under an old version.
        self.assertEqual(classify(['some/new/thing.kt']), 'app')

    def test_the_bots_own_version_bump_is_not_an_app_change(self):
        diff = (
            'diff --git a/pubspec.yaml b/pubspec.yaml\n'
            '--- a/pubspec.yaml\n'
            '+++ b/pubspec.yaml\n'
            '@@ -4 +4 @@\n'
            '-version: 1.0.0+3\n'
            '+version: 1.0.0+4\n'
        )
        self.assertEqual(classify(['pubspec.yaml'], diff), 'none',
                         'otherwise every release makes the next one look '
                         'like an app release, forever')

    def test_a_new_dependency_is_an_app_change(self):
        diff = (
            '--- a/pubspec.yaml\n'
            '+++ b/pubspec.yaml\n'
            '-version: 1.0.0+3\n'
            '+version: 1.0.0+4\n'
            '+  image: ^4.3.0\n'
        )
        self.assertEqual(classify(['pubspec.yaml'], diff), 'app')

    def test_data_plus_the_bots_bump_stays_a_data_release(self):
        diff = '-version: 1.0.0+3\n+version: 1.0.0+4\n'
        self.assertEqual(
            classify(['pubspec.yaml', 'assets/data/catalog.json'], diff),
            'data')


class Bump(unittest.TestCase):
    def test_data_only_moves_the_build_number(self):
        self.assertEqual(next_version('1.2.3', 7, 'data', 'auto'),
                         ('1.2.3', 8))

    def test_an_app_change_moves_the_patch_and_the_build(self):
        self.assertEqual(next_version('1.2.3', 7, 'app', 'auto'),
                         ('1.2.4', 8))

    def test_the_build_number_always_advances(self):
        # Android compares versionCode and nothing else; an APK whose code did
        # not move installs as a downgrade.
        for kind in ('app', 'data', 'none'):
            for level in ('auto', 'build', 'patch', 'minor', 'major'):
                _, build = next_version('1.2.3', 7, kind, level)
                self.assertEqual(build, 8, f'{kind}/{level}')

    def test_minor_and_major_reset_what_they_should(self):
        self.assertEqual(next_version('1.2.3', 1, 'app', 'minor')[0], '1.3.0')
        self.assertEqual(next_version('1.2.3', 1, 'app', 'major')[0], '2.0.0')

    def test_an_explicit_build_level_holds_the_name_still(self):
        self.assertEqual(next_version('1.2.3', 1, 'app', 'build')[0], '1.2.3')


class Messages(unittest.TestCase):
    def test_a_commit_can_ask_for_a_bigger_bump(self):
        self.assertEqual(level_from_messages('feat: rewrite [minor]'), 'minor')
        self.assertEqual(level_from_messages('breaking [MAJOR] change'),
                         'major')

    def test_silence_means_no_opinion(self):
        self.assertIsNone(level_from_messages('fix: a typo'))


class Pubspec(unittest.TestCase):
    def test_the_version_round_trips_through_the_file(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / 'pubspec.yaml'
            p.write_text(
                'name: app\n'
                'description: "Un catálogo"\n'
                'version: 1.0.0+3\n'
                'environment:\n'
                "  sdk: '>=3.0.0 <4.0.0'\n")
            self.assertEqual(read_version(p), ('1.0.0', 3))
            write_version(p, '1.0.1', 4)
            self.assertEqual(read_version(p), ('1.0.1', 4))
            # Everything else survives untouched.
            self.assertIn('description: "Un catálogo"', p.read_text())
            self.assertIn("sdk: '>=3.0.0 <4.0.0'", p.read_text())


if __name__ == '__main__':
    unittest.main()
