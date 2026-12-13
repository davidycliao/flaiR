
## <u>`flaiR`</u>: An R Wrapper for Accessing Flair NLP Library <img src="man/figures/logo.png" alt="flaiR logo" align="right" width="180"/>

[![Python dependency
compatibility](https://github.com/davidycliao/flaiR/actions/workflows/python-dependencies.yml/badge.svg?branch=develop&event=push)](https://github.com/davidycliao/flaiR/actions/workflows/python-dependencies.yml?query=branch%3Adevelop)
[![R](https://img.shields.io/badge/R-package-blue)](https://github.com/davidycliao/flaiR)
[![Docker
Image](https://img.shields.io/badge/Docker-ghcr.io-blue?logo=docker)](https://github.com/davidycliao/flaiR/pkgs/container/flair-rstudio)
[![codecov](https://codecov.io/gh/davidycliao/flaiR/graph/badge.svg?token=CPIBIB6L78)](https://codecov.io/gh/davidycliao/flaiR)
[![CodeFactor](https://www.codefactor.io/repository/github/davidycliao/flair/badge)](https://www.codefactor.io/repository/github/davidycliao/flair)

<!-- [![R](https://img.shields.io/badge/R-package-blue)](https://github.com/davidycliao/flaiR) -->

<!-- [![flaiR-Docker](https://github.com/davidycliao/flaiR/actions/workflows/docker-publish.yml/badge.svg)](https://github.com/davidycliao/flaiR/actions/workflows/docker-publish.yml) -->

<!-- <!-- ![ARM64](https://img.shields.io/badge/ARM64-M1|M2-success?logo=arm) -->

<!-- [![R](https://img.shields.io/badge/R-package-blue)](https://github.com/davidycliao/flaiR) -->

<!-- [![Docker Image](https://img.shields.io/badge/Docker-ghcr.io-blue?logo=docker)](https://github.com/davidycliao/flaiR/pkgs/container/flair) -->

<!-- README.md is generated from README.Rmd. Please edit that file -->

<div style="text-align: justify">

**flaiR** is an R package that provides convenient access to
[flairNLP/flair](https://github.com/flairNLP/flair), a powerful
Python-based NLP toolkit developed [Zalando
Research](https://engineering.zalando.com/posts/2018/11/zalando-research-releases-flair.html).

flaiR R package provides R-friendly wrapper functions integrated with R
community packages for quantitative text analysis.

<!-- Through **flaiR**, R users can easily utilize and combine various word embeddings, train deep learning models, and fine-tune the latest transformer models from Hugging Face, bridging advanced NLP techniques with popular quantitative text analysis toolkits like quanteda in the R environment. -->

<!-- Our team trains and fine-tunes the models with Flair in [our projects](). -->

</div>

<br>

## Some Useful Cases

- [Working Various Embedding Framework in
  R](https://davidycliao.github.io/flaiR/articles/tutorial.html#embedding-examples)

- [Beyond the ‘à la carte’ Embeddings
  Regression](https://davidycliao.github.io/flaiR/articles/tutorial.html#extending-contexts-embedding-regression)

- [Finetune Transformers in
  R](https://davidycliao.github.io/flaiR/articles/tutorial.html#finetune-transformers)

For more detailed tutorial instructions, please visit [Flair NLP and
flaiR for Social
Science](https://davidycliao.github.io/flaiR/articles/tutorial.html#flair-nlp-and-flair-for-social-science).

<br>

## Requirements

- R \>= 4.1.3 and reticulate \>= 1.41.
- Modern profile: Python 3.11–3.12; macOS requires native Apple Silicon
  and macOS 14+.
- Legacy profile: Python 3.9–3.12, including Intel Macs and older macOS.
- Windows, macOS (Intel or Apple Silicon), or Linux. A GPU and RStudio
  are optional.

On Linux, compiling R dependencies from source requires libpng
development headers (`libpng-dev` on Ubuntu/Debian). When using the
system Python, its development package must also provide the shared
library used by reticulate (`python3-dev` for the default Ubuntu/Debian
Python). The Docker image installs both packages automatically.

On Linux ARM64, R’s system OpenBLAS can conflict with the Torch CPU
wheel. The Docker image handles this at startup. For a native R or
RStudio session, follow the [OpenBLAS startup
instructions](https://davidycliao.github.io/flaiR/articles/quickstart.html#linux-arm64-and-openblas)
if importing Torch reports an undefined `sbgemm_` symbol.

The modern profile uses newer PyTorch releases; the legacy profile
retains older dependencies with known security advisories. Both require
trusted model artifacts because Flair checkpoint loading can execute
Python code. Read the [security and model-file
guidance](https://github.com/davidycliao/flaiR/blob/develop/SECURITY.md).

## Install flaiR from GitHub

``` r
install.packages("remotes")
remotes::install_github("davidycliao/flaiR", ref = "develop")
library(flaiR)
```

These instructions install the development version checked below.
Installation from the default GitHub branch may use different setup
steps.

Loading the R package does not initialize Python or install Python
packages. When no existing Python environment is selected or discovered,
reticulate can prepare an isolated managed environment on the first NLP
call:

``` r
sentence <- flair_data.Sentence("Flair is ready.")
```

The first use requires internet access to install Python dependencies.
Loading a pretrained tagger or embedding model can download additional
model files; later calls reuse the caches.

A project `.venv` can be discovered automatically. To request the
managed environment explicitly, use a fresh R session and set
`Sys.setenv(RETICULATE_USE_MANAGED_VENV = "yes")` before loading flaiR.
An explicit `RETICULATE_PYTHON` selection takes precedence; update or
unset it first when changing the intended environment.

To prepare a persistent environment explicitly, use a fresh R session:

``` r
library(flaiR)
install_flair(envname = "r-flair", python_version = "3.11")
reticulate::use_virtualenv("r-flair", required = TRUE)
check_flairenv()
```

Select the environment before the first Python call. Restart R before
switching from a Python environment that has already initialized. For an
existing custom environment, set `RETICULATE_PYTHON` or call
`reticulate::use_virtualenv()` before using an NLP function; flaiR
preserves that choice. R and Python must use the same architecture, such
as ARM64 for both on Apple Silicon.

The default `auto` profile uses modern dependencies, with automatic
fallback to legacy on Intel Macs (including x86 R under Rosetta) and
macOS before 14. Select a profile before loading flaiR:

``` r
options(flaiR.python_profile = "legacy")
library(flaiR)
install_flair(envname = "r-flair-legacy", python_version = "3.10", profile = "legacy")
reticulate::use_virtualenv("r-flair-legacy", required = TRUE)
check_flairenv(profile = "legacy")
```

Explicit function arguments take precedence over the R option, then the
`FLAIR_PYTHON_PROFILE` environment variable, then `auto`. `auto`
considers the platform; it does not infer a legacy profile from an
existing Python 3.9/3.10 environment. Select legacy explicitly when
keeping those Python versions.

| Profile | Python | PyTorch | Transformers | NumPy | Shared file |
|----|----|----|----|----|----|
| Modern | 3.11–3.12 | \>=2.13, \<2.14 | \>=4.51.3, \<4.52 | \>=1.26.4, \<3 | `inst/python/requirements.txt` |
| Legacy | 3.9–3.12 | \>=2.2.2, \<2.6 | \>=4.37.2, \<4.50 | \>=1.26.4, \<2 | `inst/python/requirements-legacy.txt` |

Both profiles include Flair 0.15.1 with word embeddings, Gensim \>=4.4
and SentencePiece 0.2.1. Modern supports NumPy 1 and 2, including
analysis environments using spaCy/Thinc. Legacy scikit-learn follows
Python version markers: 3.11–3.12 use \>=1.8, 3.10 uses 1.7, and 3.9
uses 1.6.

For Python environments managed outside R, choose the matching entry
point from a checkout. These pip files are explicit; they do not apply
R’s automatic platform fallback:

``` bash
python -m pip install -r requirements.txt
# For Intel Mac, older macOS, or Python 3.9/3.10:
python -m pip install -r requirements-legacy.txt
```

Each root entry point forwards to its shared file. Keep dependency
updates in those shared files so pip, R and CI use the same
requirements. Docker uses modern.

Platform-specific virtualenv, Conda, CPU-wheel and diagnostic commands
are in the [installation troubleshooting
guide](https://davidycliao.github.io/flaiR/articles/quickstart.html#troubleshooting-guide).

To pass a private package index or other pip options to the explicit
installer:

``` r
install_flair(pip_options = c("--index-url", "https://your-package-index/simple"))
```

### Verify your installation

Check the selected Python environment, then tokenize a sentence without
loading a pretrained model:

``` r
status <- check_flairenv()
if (!isTRUE(status$status)) stop(status$message)

sentence <- flair_data.Sentence("Flair is ready.")
stopifnot(length(sentence$tokens) == 4L)
```

If no environment has been selected, this check prepares the managed
environment on first use and requires internet access.

From a source checkout with flaiR installed, run the model-free R/Python
check:

``` bash
Rscript --vanilla tools/check-installation.R --python=/path/to/python
```

Add `--profile=legacy` for a legacy environment, or `--profile=modern`
to require modern. Use `--managed` instead of `--python` to request a
managed environment for that check. Omitting both uses reticulate’s
discovery rules, which may select a project `.venv`; always read the
reported path.

It checks the selected environment, tokenization, sentence splitting and
embedding-to-matrix conversion. Use `--device=mps` or `--device=cuda:0`
only when checking an available accelerator; the default is CPU. It
prints the actual Python path and returns a nonzero exit status when a
check fails.

## Installation with Docker

Build the image from the current checkout to include this version of the
R package and the shared Python dependencies:

``` bash
docker build -t flair-rstudio .
docker run -d -p 127.0.0.1:8787:8787 -e PASSWORD=choose-a-password --name flair-rstudio flair-rstudio
```

The image uses CPU PyTorch and includes flaiR. The default build uses
the host architecture, including native ARM64 on Apple Silicon. To
select a target, add `--platform linux/amd64` or
`--platform linux/arm64` to the build command. Open
<http://localhost:8787> and log in as `rstudio` with the password
supplied above. Model files are downloaded when first requested.

## Tested environments

The [dependency
workflow](https://github.com/davidycliao/flaiR/actions/workflows/python-dependencies.yml?query=branch%3Adevelop)
checks eight modern combinations (Python 3.11/3.12 on Linux x64/ARM64,
Windows x64 and macOS ARM64), ten legacy combinations (Python 3.9/3.10
on Linux x64, Windows x64 and macOS ARM64, plus Python 3.9–3.12 on macOS
Intel), and four R-only jobs. Each R-only job checks both profiles in
separate fresh processes. Runtime checks tokenize, split sentences and
convert embeddings without requesting pretrained models.

Local modern checks on **2026-12-13** used native macOS ARM64, R 4.4.1
and reticulate 1.45, including NumPy 2.4.6, spaCy 3.8.7, Thinc 8.3.6 and
sentence-transformers 5.0. Tiny local BERT and Flair checkpoints, Gensim
word embeddings, CPU/MPS tensors and tensors with gradients passed
Python/R checks. No pretrained model was downloaded or trained for those
checks.

The earlier [legacy CI
run](https://github.com/davidycliao/flaiR/actions/runs/49076229386)
passed all sixteen Python/R combinations across Linux x64, Windows x64
and both Mac architectures, plus four R-only jobs. Additional legacy
checks covered native Mac ARM Python 3.9–3.12, Conda, managed
environments, Intel Python under Rosetta, and Linux x64/ARM64 Docker.
Rosetta checks used ARM R only for native ARM Python; Intel R
integration was verified by CI.

Dependency resolution and core wheel availability are checked separately
from runtime execution. CUDA execution, native Windows ARM64,
Alpine/musl, macOS before 14 and the minimum R/reticulate versions have
no local runtime coverage. The legacy profile preserves older macOS
dependency bounds, but actual wheel availability still depends on the OS
version.

<br>

## Contribution and Open Source

<div style="text-align: justify">

R developers who want to contribute to `flaiR` are welcome – flaiR is an
open source project. We warmly invite R users who share similar
interests to join in contributing to this package. Please feel free to
shoot me an email us to collaborate on the task. Contributions – whether
they be comments, code suggestions, tutorial examples, or forking the
repository – are greatly appreciated. Please note that the `flaiR` is
released with the [Contributor Code of
Conduct](https://github.com/davidycliao/flaiR/blob/master/CONDUCT.md).
By contributing to this project, you agree to abide by its terms.

The primary communication channel for R users can be found
[here](https://github.com/davidycliao/flaiR/discussions). Please feel
free to share your insights on the
[Discussion](https://github.com/davidycliao/flaiR/discussions) page and
report any issues related to the R interface in the
[Issue](https://github.com/davidycliao/flaiR/issues) section. If the
issue pertains to the actual implementation of Flair in Python, please
submit a pull request to the offical [flair
NLP](https://github.com/flairnlp/flair).

</div>

<br>
