# Security and model files

## Current compatibility profile

The development dependency profile supports Python 3.9–3.12 and Intel Macs by
using older PyTorch and Transformers releases. It includes versions affected
by published security advisories. Installation tests, `pip check`, and
`check_flairenv()` verify compatibility; advisory review and model provenance
are separate requirements.

In particular, the shared `torch>=2.2.2,<2.6` requirement includes
[CVE-2025-32434](https://github.com/pytorch/pytorch/security/advisories/GHSA-53q9-r3pm-6pq6),
a code-execution vulnerability in `torch.load(..., weights_only=True)` fixed in
PyTorch 2.6.0. Intel macOS official wheels stop at PyTorch 2.2.2 after the
[upstream retirement of macOS x86 builds](https://dev-discuss.pytorch.org/t/pytorch-macos-x86-builds-deprecation-starting-january-2024/1690), so this
compatibility profile cannot provide that upstream fix on Intel macOS.

The scikit-learn requirement is conditional on Python: 3.11–3.12 use versions
at least 1.8, while 3.10 uses the 1.7 series and 3.9 uses the 1.6 series. These
older Python branches retain the existing compatibility range and do not meet
the 1.8 minimum. Upgrade Python to use that newer dependency baseline. The ftfy
and tqdm minimum versions are shared across all supported Python versions.

Updating only PyTorch to 2.6.0 addresses that particular advisory. A complete
dependency review must also cover later advisories, transitive dependencies,
and the APIs used by the selected Flair and Transformers versions.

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
taggers, embedding models, and custom Transformers code. A successful environment
check verifies the installed package versions and imports; it does not inspect
model contents.

## HTML output

`highlight_text()` accepts plain text and escapes source text, matched entities,
and labels when producing HTML. Colors and font names accept CSS values without
additional declarations, URLs, or HTML attributes. Supply raw text rather than
pre-escaped HTML.
