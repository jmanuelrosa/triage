import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


SCRIPT = Path(__file__).with_name("next-release.py").resolve()


class NextReleaseTests(unittest.TestCase):
    def setUp(self):
        repo = tempfile.TemporaryDirectory()
        self.addCleanup(repo.cleanup)
        self.repo = repo.name
        self.env = {**os.environ, "GIT_CONFIG_NOSYSTEM": "1", "GIT_CONFIG_GLOBAL": os.devnull}
        self.git("init", "-qb", "main")
        self.git("config", "user.name", "Release Test")
        self.git("config", "user.email", "release@example.invalid")
        self.commit("feat: initial app")

    def git(self, *args):
        subprocess.run(("git", *args), cwd=self.repo, env=self.env, check=True, capture_output=True)

    def commit(self, message):
        self.git("commit", "--allow-empty", "-m", message)

    def run_calculator(self, *tags):
        return subprocess.run(
            (sys.executable, SCRIPT), cwd=self.repo, env=self.env,
            input="\n".join(tags), text=True, capture_output=True,
        )

    def assert_release(self, tags, expected, previous=""):
        result = self.run_calculator(*tags)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, f"tag={expected}\nprevious={previous}\n")

    def assert_refused(self, tags, reason):
        result = self.run_calculator(*tags)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(reason, result.stderr)
        self.assertEqual(result.stdout, "")

    def test_initial_release_without_published_tags(self):
        self.assert_release((), "v0.1.0")

    def test_uses_highest_numeric_published_tag(self):
        self.git("tag", "v0.9.9")
        self.commit("feat: add routing rule")
        self.git("tag", "-am", "published", "v0.10.0")
        self.commit("fix: correct rule precedence")
        self.git("tag", "v0.11.0")  # The workflow only passes published tags.
        self.assert_release(("v0.9.9", "v0.11.0-rc.1", "v0.10.0"), "v0.10.1", "v0.10.0")

    def test_feature_bumps_minor(self):
        self.git("tag", "v0.4.0")
        self.commit("feat(rules): add a matcher")
        self.commit("fix: improve validation")
        self.assert_release(("v0.4.0",), "v0.5.0", "v0.4.0")

    def test_breaking_change_requires_notarization(self):
        for message in ("feat(rules)!: change defaults", "fix: change defaults\n\nBREAKING CHANGE: explicit opt-in"):
            with self.subTest(message=message):
                self.git("tag", "v0.4.0")
                self.commit(message)
                self.assert_refused(("v0.4.0",), "v1.0.0 needs Developer ID signing")
                self.git("tag", "-d", "v0.4.0")

    def test_regular_release_after_1_0_requires_notarization(self):
        self.git("tag", "v1.0.0")
        self.commit("fix: correct rule precedence")
        self.assert_refused(("v1.0.0",), "v1.0.1 needs Developer ID signing")

    def test_no_new_commits(self):
        self.git("tag", "v0.4.0")
        self.assert_refused(("v0.4.0",), "No new first-parent commits")

    def test_release_tag_must_be_on_first_parent_history(self):
        self.git("switch", "-qc", "side")
        self.commit("fix: side commit")
        self.git("tag", "v0.4.0")
        self.git("switch", "-q", "main")
        self.git("merge", "--no-ff", "side", "-m", "merge side")
        self.assert_refused(("v0.4.0",), "is not on the first-parent history")


if __name__ == "__main__":
    unittest.main()
