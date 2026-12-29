# Security and model files

## Supported versions

Security fixes are made for the latest flaiR release and the `develop` branch.
Older releases do not receive fixes; upgrade to the latest release or install
from `develop` to get them.

| Version | Supported |
|---------|-----------|
| Latest release | Yes |
| `develop` branch | Yes |
| Older releases | No |

## Reporting a vulnerability

Please do not report security vulnerabilities in public issues, discussions or
pull requests. Report them privately through GitHub's private vulnerability
reporting:
<https://github.com/davidycliao/flaiR/security/advisories/new>.

Include the flaiR version (`packageVersion("flaiR")`), the dependency profile
and Python environment reported by `check_flairenv()`, the steps to reproduce
the problem, and its expected impact. The report stays private while it is
investigated, and a fix and disclosure are coordinated through the advisory.

flaiR is an independent R interface. Vulnerabilities in Flair, PyTorch,
Transformers or other Python dependencies themselves should be reported to the
respective upstream project.

## Dependency profiles

The modern profile uses Python 3.11–3.12, PyTorch >=2.13,<2.14,
Transformers >=4.51.3,<4.52 and NumPy >=1.26.4,<3. It is the automatic default
on supported systems. This raises the PyTorch baseline beyond the fix for
[CVE-2025-32434](https://github.com/pytorch/pytorch/security/advisories/GHSA-53q9-r3pm-6pq6),
the `weights_only=True` code-execution vulnerability affecting releases through
2.5.1. A newer PyTorch version does not make arbitrary model files safe.

Modern is not free of known advisories. Its Transformers range still includes
published issues, including regular-expression denial of service in
[DonutProcessor](https://github.com/advisories/GHSA-37mw-44qp-f5jm) and
[MarianTokenizer](https://github.com/advisories/GHSA-59p9-h35m-wg4g).
The bound preserves the tested Flair/Transformers API combination; it is not a
security certification. Review the APIs and artifacts used by your analysis as
well as upstream fixes before handling untrusted content.

The legacy profile keeps Python 3.9–3.12, PyTorch >=2.2.2,<2.6,
Transformers >=4.37.2,<4.50 and NumPy <2. It retains older releases with known
advisories, including CVE-2025-32434. Automatic selection uses legacy on Intel
Macs, x86 R under Rosetta, and macOS before 14. Explicitly choose legacy to keep
Python 3.9/3.10 elsewhere. Intel official PyTorch wheels stop at 2.2.2 after the
[upstream retirement of macOS x86 builds](https://dev-discuss.pytorch.org/t/pytorch-macos-x86-builds-deprecation-starting-january-2024/1690).
Use a supported modern platform when the analysis requires a newer dependency
baseline.

Legacy scikit-learn uses Python-specific markers: Python 3.11–3.12 use >=1.8,
3.10 uses the 1.7 series, and 3.9 uses the 1.6 series. The ftfy and tqdm minimums
are shared by both profiles. Modern permits NumPy 2; legacy does not.

Installation tests, `pip check` and `check_flairenv()` verify dependencies and
imports. They do not audit all transitive dependencies or model contents.
Profile selection and installation commands are documented in the
[quick start](https://davidycliao.github.io/flaiR/articles/quickstart.html).

### Transformers serving

[GHSA-p9cj-vqc4-6qf6](https://github.com/advisories/GHSA-p9cj-vqc4-6qf6)
lists Transformers before 5.25.0. Both profiles fall in that range. Flair
0.15.1 requires Transformers below 5, so neither profile includes the fix.

flaiR uses local Python calls and does not start a Transformers server.
Do not run `transformers serve` or `transformers-cli serve` in either
environment. If serving is needed, use a separate environment with a
patched Transformers release (at least 5.25.0) and keep remote code
disabled. Disabling remote code alone does not prevent resource exhaustion.

## Treat model artifacts as executable code

Flair 0.15.1 loads model checkpoints using Python pickle through PyTorch with
`weights_only=False`. Loading these artifacts can execute Python code, including
on a newer PyTorch release. flaiR exposes the upstream model loaders and Python
modules directly.

Use model files and repositories whose publishers and contents you trust.
Keep the source and revision of downloaded models with your analysis. Review
model artifacts and custom Python modules before loading them into an R session
that has access to private files or credentials.

The same trust requirement applies to local `.pt`/`.pkl` files, downloaded Flair
taggers, embedding models, custom Transformers code, and pickle-based caches
such as sqlitedict files. A successful environment
check verifies the installed package versions and imports; it does not inspect
model contents.

## HTML output

`highlight_text()` accepts plain text and escapes source text, matched entities,
and labels when producing HTML. Colors and font names accept CSS values without
additional declarations, URLs, or HTML attributes. Supply raw text rather than
pre-escaped HTML.
