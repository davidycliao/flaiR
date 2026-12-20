# Website build

Run from the repository root with R, pkgdown >= 2.2.0, rmarkdown, xml2,
Python 3, and the DOM parser listed in requirements-docs.txt:

First render README.Rmd to README.md using the project's safe, non-executing
render settings. The website reads README.md; the script stops with a reminder
if README.Rmd is newer, rather than executing README code or using a stale copy.

    python3 -m pip install -r tools/requirements-docs.txt
    PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tools -p 'test_docs_site.py'
    Rscript --vanilla tools/build-docs.R --output=/tmp/flair-site-review

The output directory must be new or empty. The build never replaces docs/
or publishes anything. Review the generated site and its JSON reports before
syncing it to docs/ or deploying it. The output includes an empty .nojekyll
file so GitHub Pages serves generated assets directly.

The build copies only package/documentation sources and the existing article
assets it needs. It does not copy model weights or training directories. It
disables reference example evaluation and converts Rmd chunks to ordinary
Markdown code fences before rendering articles. Inline R is displayed as code.
A nonexistent Python selection and offline Python/model flags provide an
additional guard against accidental NLP calls.

Tutorial prose and code come from the current source. Historical output is
retained only when the displayed chunk code matches the previous HTML, ignoring
blank lines and trailing whitespace. Changed/unmatched chunks lose their old
output. Figures and widget dependencies for matched chunks are retained.
Every retained output is marked historical; it is not a new training or
compatibility result. The preservation report lists retained and discarded
outputs and figures. Supply --baseline=/path/to/previous/site to change the
historical source; the default is docs/.

A fresh output tree removes obsolete generated pages. Configured legacy URLs
become redirects, which pkgdown excludes from its regenerated search/sitemap.
The final audit checks every local href/src path against actual directory-entry
spelling, including case, checks HTML fragments and assets, and rejects legacy
redirects that remain searchable. The build fails before exporting the site if
any issue remains.

When the audited directory is itself a Git worktree root, the audit also reads
the Git index. Every indexed path must match the exact spelling of physical
directory entries, and no two indexed paths may collide after case folding.
This detects stale uppercase index entries that can survive case-only file
renames on macOS. The audit reports these problems without changing the index
or filesystem. Auditing a nested docs/ directory does not audit its parent
source repository's index.

An existing site can be audited independently without running the build:

    python3 tools/docs_site.py audit docs --report=/tmp/flair-site-audit.json

After changing only redirect metadata, refresh a reviewed artifact without
rendering articles or reference pages again:

    Rscript --vanilla tools/build-docs.R --refresh-only=/tmp/flair-site-review

The implementation uses pkgdown 2.2 internal helpers for article indexes,
redirects, and sitemaps; review these calls when upgrading pkgdown.

# Installation checks

With flaiR installed from this checkout, run the R/Python bridge check using an
explicit Python executable:

    Rscript --vanilla tools/check-installation.R --python=/path/to/python

Use `--managed` instead of `--python` to request reticulate's managed setup,
which is what a new user gets. That choice clears interpreter overrides only
inside the diagnostic process. Without either flag, reticulate's normal
discovery runs: `RETICULATE_PYTHON`, an active `VIRTUAL_ENV`, a `venv`/`.venv`
in the working directory (for example this repository's own `.venv` when run
from the repository root), an `r-flair` environment, or
`~/.virtualenvs/r-reticulate` all take priority over the managed environment.
The script prints a note when `VIRTUAL_ENV` or a local virtual environment is
present, and reports the reason the interpreter was selected.

The default device is CPU. Use `--device=mps` or `--device=cuda:0` for a small
tensor check on hardware that supports that device. An unavailable requested
device fails explicitly. No model is loaded, downloaded, or trained. With
`--managed`, or when discovery finds no other Python, reticulate may prepare its
managed environment on first use; package installation can require network
access.

The script prints R/Python versions, the installed package path, the selected
interpreter and why it was selected, active dependency versions, accelerator
availability, and the result of tokenization, sentence splitting and embedding
conversion. It exits with status 1 on failure. It does not update an explicitly
selected environment.
