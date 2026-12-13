"""Safety checks for static article conversion and exact-case site audits."""
import importlib.util
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location("docs_site", Path(__file__).with_name("docs_site.py"))
site = importlib.util.module_from_spec(spec)
spec.loader.exec_module(site)


class StaticDocsTests(unittest.TestCase):
    def test_only_unchanged_code_keeps_historical_output(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source, baseline, stage = [root / n for n in ("source", "baseline", "stage")]
            (source / "vignettes").mkdir(parents=True)
            (baseline / "articles").mkdir(parents=True)
            old = ('<div class="sourceCode"><pre><code>x &lt;- 1\n#&gt; 1</code></pre></div>'
                   '<p><img src="tutorial_files/figure.png"></p>')
            (baseline / "articles/tutorial.html").write_text(old)
            article = source / "vignettes/tutorial.Rmd"
            article.write_text("---\ntitle: Tutorial\n---\n" + site.FENCE +
                               "{r include=FALSE}\nstop('must never run')\n" + site.FENCE +
                               "\n" + site.FENCE + "{r}\nx <- 1\n" + site.FENCE + "\n")
            report = root / "report.json"
            site.prepare(source, baseline, stage, report)
            generated = (stage / "vignettes/tutorial.Rmd").read_text()
            self.assertNotIn("must never run", generated)
            self.assertNotIn("{r", generated)
            self.assertIn("#&gt; 1", generated)
            self.assertIn("figure.png", generated)
            self.assertIn("not rerun", generated)
            article.write_text(article.read_text().replace("x <- 1", "x <- 2"))
            site.prepare(source, baseline, stage, report)
            self.assertNotIn("#&gt; 1", (stage / "vignettes/tutorial.Rmd").read_text())
            self.assertEqual(json.loads(report.read_text())["tutorial.Rmd"]["retained_output_chunks"], 0)

    def test_previous_safe_build_outputs_are_reusable(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "tutorial.html"
            path.write_text('<div class="sourceCode"><pre><code>x &lt;- 1</code></pre></div>'
                            '<div class="historical-output"><p class="text-muted">Old caption</p>'
                            '<pre><code>#&gt; 1</code></pre><p><img src="figure.png"></p></div>'
                            '<pre><code>Handwritten example in source prose</code></pre>')
            records, _ = site.old_outputs(path)
            self.assertEqual(records[0]["key"], "x <- 1")
            self.assertIn("figure.png", "".join(records[0]["html"]))
            self.assertNotIn("Old caption", "".join(records[0]["html"]))
            self.assertNotIn("Handwritten example", "".join(records[0]["html"]))

    def test_audit_checks_case_assets_and_fragments(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "reference").mkdir()
            (root / "reference/Sentence.html").write_text('<h1 id="good">Sentence</h1>')
            (root / "index.html").write_text(
                '<a href="reference/sentence.html#good">Wrong case</a>'
                '<a href="reference/Sentence.html#missing">Bad fragment</a>'
                '<img src="missing.png">')
            problems = {r["problem"] for r in site.audit(root)["issues"]}
            self.assertEqual(problems, {"case", "anchor", "missing"})
            site.normalize(root)
            self.assertNotIn("case", {r["problem"] for r in site.audit(root)["issues"]})

    def test_redirects_cannot_remain_in_search(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "old.html").write_text(
                '<meta http-equiv="refresh" content="0;url=index.html">')
            (root / "search.json").write_text(json.dumps([
                {"path": "https://davidycliao.github.io/flaiR/old.html", "title": "Removed API"}]))
            self.assertIn("indexed-redirect", {r["problem"] for r in site.audit(root)["issues"]})

    def test_404_repair_preserves_inline_analytics(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            page = root / "404.html"
            page.write_text('<script src="https://davidycliao.github.io/flaiR/NA">'
                            "gtag('config', 'existing-id');</script>")
            site.normalize(root)
            self.assertIn("existing-id", page.read_text())
            self.assertNotIn("/NA", page.read_text())
            self.assertEqual(site.audit(root)["issues"], [])


@unittest.skipUnless(shutil.which("git"), "Git is required for index regression checks")
class GitIndexAuditTests(unittest.TestCase):
    @staticmethod
    def git(root, *arguments, **kwargs):
        environment = {key: value for key, value in os.environ.items()
                       if key not in {"GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE"}}
        return subprocess.run(["git", "-C", str(root), *arguments], env=environment,
                              capture_output=True, check=True, timeout=15, **kwargs)

    def initialize(self, root):
        self.git(root, "init", "--quiet")
        self.git(root, "config", "core.ignorecase", "false")
        return self.git(root, "hash-object", "-w", "--stdin", input=b"<h1>Actual page</h1>\n").stdout.strip().decode()

    def add_index_path(self, root, blob, relative):
        self.git(root, "update-index", "--add", "--cacheinfo", "100644", blob, relative)

    def test_ghost_case_entries_are_detected_and_index_only_cleanup_passes(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            blob = self.initialize(root)
            pairs = [
                ("reference/flaiR.html", "reference/flair.html"),
                ("reference/flair_data.Sentence.html", "reference/flair_data.sentence.html"),
                ("reference/flair_models.Sequencetagger.html", "reference/flair_models.sequencetagger.html"),
            ]
            (root / "reference").mkdir()
            original = b"<h1>Actual page</h1>\n"
            for ghost, canonical in pairs:
                (root / canonical).write_bytes(original)
                self.add_index_path(root, blob, canonical)
                self.add_index_path(root, blob, ghost)
            report = site.audit(root)
            self.assertTrue(report["git_index"]["checked"])
            self.assertEqual(report["counts"]["git_index_paths"], 6)
            mismatches = {row["file"]: row["actual"] for row in report["issues"]
                          if row["problem"] == "git-index-case"}
            self.assertEqual(mismatches, dict(pairs))
            collisions = [row for row in report["issues"]
                          if row["problem"] == "git-index-casefold-duplicate"]
            self.assertEqual(len(collisions), 3)
            # Repair only the temporary index, mirroring the publishing fix.
            for ghost, _ in pairs:
                self.git(root, "update-index", "--force-remove", ghost)
            clean = site.audit(root)
            self.assertEqual(clean["issues"], [])
            self.assertEqual(clean["counts"]["git_index_paths"], 3)
            for _, canonical in pairs:
                self.assertEqual((root / canonical).read_bytes(), original)

    def test_missing_index_path_is_reported(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            blob = self.initialize(root)
            self.add_index_path(root, blob, "missing.html")
            self.assertIn("git-index-missing", {row["problem"] for row in site.audit(root)["issues"]})

    def test_nested_site_does_not_audit_parent_repository_index(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            blob = self.initialize(root)
            self.add_index_path(root, blob, "outside-missing.txt")
            docs = root / "docs"
            docs.mkdir()
            (docs / "index.html").write_text("<h1>Site</h1>")
            report = site.audit(docs)
            self.assertFalse(report["git_index"]["checked"])
            self.assertEqual(report["git_index"]["reason"], "not-worktree-root")
            self.assertEqual(report["issues"], [])


if __name__ == "__main__":
    unittest.main()
