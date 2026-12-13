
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
- Python 3.9–3.12 for NLP tasks; Python 3.11 is recommended.
- Windows, macOS (Intel or Apple Silicon), or Linux. A GPU and RStudio
  are optional.

On Linux, compiling R dependencies from source requires libpng
development headers (`libpng-dev` on Ubuntu/Debian). When using the
system Python, its development package must also provide the shared
library used by reticulate (`python3-dev` for the default Ubuntu/Debian
Python). The Docker image installs both packages automatically.

The current cross-platform dependency profile includes older releases
with known security advisories. Load only model artifacts from trusted
sources; Flair checkpoint loading can execute Python code. Read the
[security and model-file
guidance](https://github.com/davidycliao/flaiR/blob/develop/SECURITY.md)
before preparing an environment or loading pretrained models.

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

The shared Python dependency specification is
[`inst/python/requirements.txt`](https://github.com/davidycliao/flaiR/blob/develop/inst/python/requirements.txt).
It selects Flair 0.15.1 with word embeddings, Gensim \>= 4.4, and
SentencePiece 0.2.1. The PyTorch, Transformers, and NumPy upper bounds
preserve compatibility with Intel Mac PyTorch wheels. Tokenizers and
other transitive dependencies are resolved with Flair and Transformers
rather than installed separately.

The root `requirements.txt` forwards to that same specification. Keep
dependency updates in the shared file so pip, R, and Docker select the
same profile. Python 3.11–3.12 retain `scikit-learn>=1.8`; Python 3.10
uses the 1.7 series and Python 3.9 uses the 1.6 series. The older
branches and Intel Mac PyTorch are compatibility options with the
security limitations described above.

For a Python environment managed outside R, install the same
requirements from a checkout:

``` bash
python -m pip install -r requirements.txt
```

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

Use `--managed` instead of `--python` to request a managed environment
for that check. Omitting both uses reticulate’s discovery rules, which
may select a project `.venv`; always read the reported path.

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

[GitHub Actions at
`131d51d`](https://github.com/davidycliao/flaiR/actions/runs/49069026855)
passed on **2026-12-13**: sixteen Python 3.9–3.12 / R integration jobs
across Linux x64, Windows x64, macOS Apple Silicon, and macOS Intel,
plus four R-only jobs verifying installation without initializing
Python. These checks use CPU operations and construct their own token
embeddings without downloading models.

The following additional local checks used the **flaiR 0.1.8 development
checkout** on **2026-12-13**. Each row records the scope of that local
check.

| Environment | Python | Validation completed |
|----|----|----|
| macOS Apple Silicon | 3.9, 3.10, 3.11, 3.12 | Clean virtualenv installation, dependency checks, and R/Flair integration |
| macOS Apple Silicon, managed environment | 3.12.16 | First-use Python and dependency installation, dependency checks, and R/Flair integration |
| macOS Intel via Rosetta | 3.12 | x86_64 Python installation, dependency checks, and Python backend; Intel R integration was not tested |
| Linux ARM64 Docker | 3.12.3 | Image build and R/Flair integration in an ARM64 VM |
| Linux x64 Docker via emulation | 3.12.3 | Image build and R/Flair integration on an ARM64 host |
| Windows x64 | 3.9, 3.10, 3.11, 3.12 | Dependency resolution and core binary wheel availability only; installation and runtime were not tested |

The explicit `install_flair()` installer was tested with Python 3.10.13
in a fresh environment. R integration checks covered environment
validation, tokenization, sentence splitting, and token embedding
conversion; the managed environment check covered environment validation
and tokenization. All installed Mac Python environments also passed
dependency checks.

Dependency resolution and binary wheel selection for the core compiled
packages passed for Python 3.9–3.12 on macOS Intel, Windows x64, Linux
x64, and Linux ARM64 (16 combinations). Resolution alone does not verify
installation or execution. Intel Mac selected PyTorch 2.2.2; the other
tested environments selected 2.5.1 (CPU wheels on Linux x64 and
Windows).

The Mac R checks used R 4.4.1 and reticulate 1.45; Docker used R 4.4.3
and reticulate 1.47. Docker builds reused cached layers, and container
runtime checks ran offline on CPU. Conda, GPU execution, and the minimum
declared R/reticulate versions were not covered by these checks.

Additional checks on the updated shared profile covered all four native
Mac ARM Python versions again, a fresh Conda-forge Python 3.11
environment, and an explicitly requested managed environment. The
R/Python bridge passed environment validation, tokenization, splitting
and embedding conversion. CPU and MPS tensors with and without gradients
were also converted successfully; no model was downloaded or trained for
these checks.

The shared profile and root entry point were each resolved for Python
3.9–3.12 on Windows x64, Linux x64/ARM64, and macOS ARM64/Intel (20
targets per entry), with identical results. These checks validate
resolution and core wheel availability, rather than claiming native
execution on all 20 targets.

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
