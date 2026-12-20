
<!-- README.md is generated from README.Rmd. Please edit that file -->

## <u>`flaiR`</u>: An R Interface to Flair NLP <img src="man/figures/logo.png" alt="flaiR logo" align="right" width="180"/>

[![Python dependency
compatibility](https://github.com/davidycliao/flaiR/actions/workflows/python-dependencies.yml/badge.svg?branch=develop&event=push)](https://github.com/davidycliao/flaiR/actions/workflows/python-dependencies.yml?query=branch%3Adevelop)
[![R](https://img.shields.io/badge/R-package-blue)](https://github.com/davidycliao/flaiR)
[![Docker
Image](https://img.shields.io/badge/Docker-ghcr.io-blue?logo=docker)](https://github.com/davidycliao/flaiR/pkgs/container/flair-rstudio)
[![CodeFactor](https://www.codefactor.io/repository/github/davidycliao/flair/badge)](https://www.codefactor.io/repository/github/davidycliao/flair)

**flaiR** brings [Flair](https://github.com/flairNLP/flair), the Python
NLP framework developed by [Zalando
Research](https://engineering.zalando.com/posts/2018/11/zalando-research-releases-flair.html),
to R. It wraps named entity recognition, part-of-speech tagging, text
classification and embeddings in R functions that return data tables, so
the results plug straight into quanteda and other R text-analysis tools.

> **Note:** flaiR is an independent R version of Flair, built for R
> users. It is not developed, maintained, or endorsed by the Flair
> authors or Zalando Research. The underlying NLP models and methods
> belong to the [Flair project](https://github.com/flairNLP/flair); if
> you use flaiR in research, please also cite Flair.

## Installation

``` r
install.packages("remotes")
remotes::install_github("davidycliao/flaiR", ref = "develop")
```

flaiR needs R \>= 4.1.3 and Python 3.9–3.12. Loading the package does
not start Python, so load flaiR before other code starts Python in the
same session. On the first NLP call, reticulate prepares an isolated
environment with Flair, PyTorch and Transformers, which needs internet
access. Pretrained models are downloaded the first time you load them
and cached afterwards. Loading also sets a few PyTorch-related
environment variables, only when you haven’t set them yourself; `?flaiR`
lists them.

To keep a persistent environment instead, run this in a fresh R session:

``` r
library(flaiR)
install_flair(envname = "r-flair")
reticulate::use_virtualenv("r-flair", required = TRUE)
check_flairenv()
```

If R finds an existing Python first (`RETICULATE_PYTHON`, an active
`VIRTUAL_ENV`, a project `.venv`, an `r-flair` virtualenv or Conda
environment, or `~/.virtualenvs/r-reticulate`), flaiR uses that one. The
startup message and `check_flairenv()` report which Python is in use and
why.

There are two dependency profiles:

| Profile          | Python    | Use it for                                   |
|------------------|-----------|----------------------------------------------|
| Modern (default) | 3.11–3.12 | Linux, Windows, Apple Silicon on macOS 14+   |
| Legacy           | 3.9–3.12  | Intel Macs, macOS before 14, Python 3.9/3.10 |

flaiR switches to legacy automatically on Intel Macs and older macOS. To
choose it yourself, set `options(flaiR.python_profile = "legacy")`
before `library(flaiR)`.

The [installation
guide](https://davidycliao.github.io/flaiR/articles/quickstart.html)
covers profiles in detail, Conda, Linux ARM64, pip-only setups, private
package indexes, troubleshooting and the [tested
platforms](https://github.com/davidycliao/flaiR/actions/workflows/python-dependencies.yml?query=branch%3Adevelop).

## Quick example

``` r
library(flaiR)

tagger <- load_tagger_ner("ner")
texts <- c("Angela Merkel met Emmanuel Macron in Paris.",
           "Google opened a new office in Taipei.")

get_entities(texts, doc_ids = c("doc1", "doc2"), tagger = tagger)
```

## Docker

``` bash
docker build -t flair-rstudio .
docker run -d -p 127.0.0.1:8787:8787 -e PASSWORD=choose-a-password --name flair-rstudio flair-rstudio
```

Open `http://localhost:8787` and log in as `rstudio`. The image includes
flaiR and CPU PyTorch.

## Learn more

- [Flair NLP and flaiR for Social
  Science](https://davidycliao.github.io/flaiR/articles/tutorial.html#flair-nlp-and-flair-for-social-science)
  (full tutorial)
- [Working with embeddings in
  R](https://davidycliao.github.io/flaiR/articles/tutorial.html#embedding-examples)
- [Beyond ‘à la carte’ embedding
  regression](https://davidycliao.github.io/flaiR/articles/tutorial.html#extending-contexts-embedding-regression)
- [Fine-tuning transformers in
  R](https://davidycliao.github.io/flaiR/articles/tutorial.html#finetune-transformers)

## Security

Flair model files are loaded with Python’s pickle and can run code, so
only load models you trust. The legacy profile keeps older PyTorch and
Transformers releases with known security advisories. See
[SECURITY.md](https://github.com/davidycliao/flaiR/blob/develop/SECURITY.md).

## Contributing

Contributions are welcome: comments, code, tutorial examples or forks.
Ask questions and share ideas in
[Discussions](https://github.com/davidycliao/flaiR/discussions), and
report flaiR bugs in
[Issues](https://github.com/davidycliao/flaiR/issues). Problems in Flair
itself belong in the [Flair
repository](https://github.com/flairNLP/flair).
