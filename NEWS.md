# flaiR (development version)

## Breaking and behavior changes

- `predict_label()` and `flair_data.Sentence()` require a single string as
  `text`. A character vector of length other than 1 is now an error instead of
  being treated silently as one pre-tokenized sentence. Use `lapply()` for
  several texts; pass a list of strings to `flair_data.Sentence()` for
  pre-tokenized input.
- `install_python_package()` and `uninstall_python_package()`: `python_path`
  now defaults to the Python of the running R session
  (`reticulate::py_exe()`) instead of `python3` on the `PATH`. They stop if
  Python has not started yet, and in reticulate's managed `py_require()`
  environment they point to `reticulate::py_require()`. pip is no longer
  upgraded automatically (new `upgrade_pip = FALSE`). `uninstall_python_package()`
  gains `confirm = FALSE`: interactive sessions ask first, non-interactive
  sessions need `confirm = TRUE`.
- `get_entities()`: `device` now defaults to `NULL`, which runs on the device
  the tagger is on (as calls without `device` effectively did before, e.g. the
  GPU on CUDA machines) and sets `flair.device` to match for the call. An
  explicit `device`, including `"cpu"`, is honored: the tagger and
  `flair.device` are set for the call and restored afterwards.
- `get_entities()` predicts in real batches of `batch_size`, grouping texts of
  similar length. Output order, doc IDs and entities are unchanged; scores can
  differ around the sixth decimal. On a CPU, large batches of very uneven texts
  can be slower; `batch_size = 1` predicts one text at a time.
- `get_pos()`: `score` is full precision (no longer rounded to 4 decimals);
  rows for missing or empty texts use typed `NA`s and `text_id` is a character
  column. Supplying both `tagger` and `language` warns, and a span (NER) tagger
  is an error.
- `load_tagger_ner()` and `load_tagger_pos()` print their tag tables with
  `message()`, so `suppressMessages()` silences them.
  `get_tagger_tags()$person` no longer includes OntoNotes `PERCENT` tags.
- When Flair cannot be imported or Python cannot start, the `flair_*()`
  wrappers, `import_flair()`, `load_tagger_ner()` and `load_tagger_pos()` stop
  with an error of class `flaiR_import_error` that points to `check_flairenv()`
  and `install_flair()`.
- `show_flair_cache()` only lists the cache; use `clear_flair_cache()` to
  delete it.
- `library(flaiR)` no longer overwrites `KMP_DUPLICATE_LIB_OK`,
  `OMP_NUM_THREADS`, `MKL_NUM_THREADS`, `PYTORCH_ENABLE_MPS_FALLBACK`,
  `GRPC_PYTHON_BUILD_SYSTEM_OPENSSL`/`_ZLIB`, `PYTHONNOUSERSITE` or
  `options(reticulate.prompt)` when they are already set, and restores the
  values it set when unloaded. See `?flaiR`.
- `install_flair()` stops before installing when `envname` already exists with
  a Python that differs from `python_version` or is outside the profile's
  supported range.
- `flair_embeddings.TransformerWordEmbeddings()` and
  `flair_embeddings.TransformerDocumentEmbeddings()` gain a trailing `...`
  passed to Flair (for example `layer_mean`, `cls_pooling`). Defaults are
  unchanged.
- Datasets: `cc_muller` is no longer a grouped tibble; `uk_immigration` and
  `de_immigration` are plain tibbles without readr's `spec`/`problems`
  attributes; `hatespeech_zh_tw` no longer has a byte-order mark at the start
  of every value, so `label == "1"` works (926 `"0"`, 74 `"1"`).
- `stringr` is no longer a dependency, and the unused Suggests `float`, `lgr`,
  `RcppArmadillo`, `renv` and `devtools` were dropped.

## Bug fixes

- `get_entities()`: `device = "mps"` works on Apple silicon (every text used to
  fail); `"cuda:<n>"` and `"mps"` are validated and unavailable devices fall
  back to the CPU with a warning. Entities are read from the tagger's own label
  type, so models whose layer is not called `"ner"` return results. Texts with
  an `NA` doc ID are processed, warnings name the text position and doc ID, and
  device and garbage-collection messages appear only with `verbose = TRUE`.
- `get_pos()` reads tokens, tags and scores from Flair objects instead of
  parsing printed labels, tags texts with an `NA` doc ID, and no longer prints
  the tag dictionary when loading a model through `language`.
- `map_entities()` keeps OntoNotes tags (PERSON, GPE, DATE, ...) with default
  colors, shows other tags in gray, and no longer errors when no CoNLL tag is
  present. Output for CoNLL tags is unchanged.
- `highlight_text()` highlights entities next to Chinese, Japanese, Korean,
  Thai, Lao, Khmer and Myanmar characters.
- `load_tagger_ner()` lists CoNLL `PER` tags under Person, `QUANTITY` under
  Numbers, and other labels under a new Other row.
- `flair_embeddings.StackedEmbeddings()` accepts any Flair token embedding,
  including custom subclasses, and rejects document embeddings, empty lists
  and non-Python objects with clear messages.
- `process_embeddings()` and `embeddings_to_matrix()` give clear errors for
  empty or mismatched token embeddings, unknown strategies and non-3-D input.
- `clear_flair_cache()` and `show_flair_cache()` honor `FLAIR_CACHE_ROOT` and
  use `USERPROFILE\.flair` on Windows, like Flair. In a `FLAIR_CACHE_ROOT`
  folder, `clear_flair_cache()` deletes only Flair's `models`, `embeddings`
  and `datasets` folders and keeps everything else; it refuses a root folder
  and any folder that is or contains a home folder or the working directory.
- `check_batch_size()` rejects `NA`, `Inf` and vectors.

## Installation and environment

- The startup message names the Python that reticulate will use and why
  (`RETICULATE_PYTHON`, `VIRTUAL_ENV`, a project `.venv`, an `r-flair`
  environment, `~/.virtualenvs/r-reticulate` or the managed environment), with
  the `RETICULATE_USE_MANAGED_VENV = "yes"` fix where relevant.
- If a Python other than reticulate's managed environment is already running
  when flaiR is loaded, flaiR skips `reticulate::py_require()` and explains how
  to restart R or install the requirements. A running managed environment
  still gets flaiR's requirements added, as before.
- An invalid `FLAIR_PYTHON_PROFILE` or `options(flaiR.python_profile)` value no
  longer makes `library(flaiR)` fail: flaiR falls back to `"auto"` with a
  startup message. `install_flair()` and `check_flairenv()` still report the
  error, naming the setting and its value.
- `check_flairenv()` starts Python the same way the NLP functions do, so an
  `r-flair` environment is picked consistently. It returns a new `selection`
  element, its messages name the selected Python, the reason and a matching
  fix, and it suggests `FLAIR_PYTHON_PROFILE=legacy` when the installed
  packages match the legacy profile.
- `check_flairenv()` no longer fails with "No module named packaging" in a bare
  environment; it lists every unmet requirement.
- `install_flair()`'s final message names the profile and, for a non-default
  profile, how to keep it with `FLAIR_PYTHON_PROFILE`. The help page explains
  that Linux x86_64 installs CUDA PyTorch wheels by default and shows the
  CPU-only `pip_options` route.

## Documentation and data

- The Flair authors are no longer listed in `Authors@R`. The README now states
  that flaiR is an independent R version of Flair, not endorsed by the Flair
  authors or Zalando Research.
- New Title and Description in `DESCRIPTION`, citing Akbik et al. (2019);
  `URL` lists the website and the GitHub repository.
- Dataset documentation corrected: dimensions, column types and sources
  (`de_immigration` is German Bundestag speeches for 2010 from ParlSpeech V2),
  the `cc_muller` year (2022) and its missing metadata, and IEEE Access 2022
  for `hatespeech_zh_tw`. Sources are linked by DOI, and the data examples run.
- Examples that need Python or download models are inside `\dontrun{}`; the
  `highlight_text()`, `map_entities()` and `embeddings_to_matrix()` examples
  run without Python. Broken examples were fixed (`predict_label()`,
  `flair_splitter()`, `flair_embeddings.StackedEmbeddings()`,
  `get_tagger_tags()`, `flair_models.Sequencetagger()`).
- Help pages now say which wrappers return a class and which an instance,
  explain the Transformer layer defaults, add a security note on loading only
  trusted models, describe the `device` options, and document the session
  settings in `?flaiR`.
- README: removed the Codecov badge and the dead Code of Conduct link, and
  clarified how the Python environment is selected. `SECURITY.md` documents
  supported versions and private vulnerability reporting. Tutorial fixes for
  the RNN classifier label type, the prediction snippet and the BERT plot.

## Internal and CI

- Removed unused internal helpers (`install_dependencies()`,
  `initialize_modules()`, `get_system_info()`, `print_status()`,
  `verify_embeddings()`, `log_msg()`).
- The test suite was rewritten. Python tests skip unless an interpreter with
  Flair is available (`FLAIR_TESTS_REQUIRE_PYTHON=true` turns the skips into
  failures), model tests run only with cached models, and R logic is tested
  with mocks. Tests run sequentially.
- CI: the R-only job runs the full suite and checks that Python is never
  started, including on R oldrel-1; the Python job runs the full suite against
  Flair; the Docker check runs examples and tests; manual Python 3.9/3.10
  workflows use the legacy profile; Dependabot targets `develop` with grouped
  updates.
- `flaiR.Rproj` no longer stores machine-specific paths, and `README.html` is
  excluded from the package build.

# flaiR 0.1.8 (development)

## Installation and compatibility

- Added modern and legacy Python dependency profiles. Modern uses Python
  3.11–3.12, PyTorch >=2.13,<2.14, Transformers >=4.51.3,<4.52, and NumPy
  >=1.26.4,<3, including NumPy 2 analysis environments. Legacy preserves Python
  3.9–3.12, PyTorch <2.6 and NumPy <2.
- Profile selection is shared by loading, installation and diagnostics. Automatic
  selection uses legacy on Intel Macs, x86 R under Rosetta and macOS before 14;
  other systems use modern. Python 3.9/3.10 elsewhere requires explicit legacy.
  Function arguments override the R option, then the environment variable.
- Each root pip entry point forwards to its matching packaged requirements;
  CI checks both routes before downloading dependencies. The runtime matrix
  covers eight modern and ten legacy targets, including Linux ARM64 modern.
- Environment diagnostics report the effective profile and Python range, identify
  unsupported Flair versions and preserve causes of architecture, version and
  shared-library failures. Inactive requirement markers are excluded.
- Loading flaiR declares Python requirements without initializing Python or
  installing packages. The first NLP call can use reticulate's isolated managed
  environment; explicitly selected environments are preserved.
- `install_flair(profile=...)` installs the complete selected profile in a separate
  virtualenv. Installation failures remain R errors. Both profiles include
  Flair 0.15.1, Gensim word embeddings and SentencePiece.
- Explicit installation passes a requirements file to pip so reticulate versions
  that strip quotes from package arguments cannot break Python version markers.
- Linux ARM64 Docker and CI preload the Torch wheel's OpenBLAS before starting
  R, avoiding a collision with the system library. Checks cover R real/complex
  matrix operations and Torch float/BF16 operations; diagnostics link to the
  matching native R/RStudio startup instructions.
- Transformer wrappers stop forwarding the unsupported `memory_efficient`
  argument and warn when callers supply it.

## Fixes

- Embedding extraction moves tensors to CPU and detaches them before NumPy
  conversion, supporting MPS/CUDA tensors and tensors with gradients without
  changing the original tensor.
- `highlight_text()` escapes input and labels, matches entity names literally,
  resolves overlapping matches once, and validates every mapping and CSS value.
- `map_entities()` excludes missing-result rows before grouping, so mixed NER
  results produce a valid highlighting map.
- `predict_label()` reads the classifier's annotation layer, preserving the
  prediction when a sentence already contains labels from another task.
- Explicit installation preserves repeated pip option flags. Legacy Python
  package helpers respect the selected interpreter and check subprocess status
  when verifying installation and removal.
- POS output for missing text preserves the document ID and returns a missing
  `text_id` value instead of accidentally storing an R function.
- NER output preserves document IDs and the requested `text_id` column for
  missing text, zero entities, and processing errors.
- `check_flairenv()` retains its `flair_version` result field when Flair is
  absent, and Python-version validation rejects malformed or incomplete strings.
- Source archives exclude local virtualenvs. The MIT license stub uses the
  format expected by R package checks.

## Documentation

- The quick start includes per-platform virtualenv and Conda setup, a common
  installation error table, and a model-free installation-check script.
- Security guidance records known dependency advisories and the executable-code
  trust boundary of Flair model checkpoints. Native cross-platform CI results
  are recorded separately from the earlier local installation checks.
- Installation instructions now cover managed environments, explicit virtualenvs,
  architecture matching, and Docker builds from the current checkout.
- The website records installation checks with their native, emulated, or
  dependency-resolution scope. See the
  [tested environments](https://davidycliao.github.io/flaiR/articles/quickstart.html#tested-environments-and-help)
  for the tested checkout and limitations; these are not published-release CI
  results.
- Reference navigation and retained legacy URLs are updated. Tutorial output
  retained from earlier runs is labeled as historical and is not rerun during
  the website build.

# flaiR 0.1.7 (2025-01-06)

<div style="text-align: justify">

## 🛠️ Infrastructure
- Improved GitHub Actions workflow with security features
- Added support for both AMD64 and ARM64 architectures
- Improved system dependencies and package versions
- Enhanced startup messages for both Docker and local installations
- Enhanced dependency management

## 📝 Documentation
- Updated installation guide for different architectures
- Added system requirements and troubleshooting info

For installation instructions and documentation, visit our [Quick Start Guide](https://davidycliao.github.io/flaiR/articles/quickstart.html).

</div>

&nbsp;

-----

# flaiR 0.0.7 (2024-12-31)

<div style="text-align: justify">


## Major Changes

This release brings significant enhancements to streamline natural language processing workflows in R, introducing Docker support and unified function interfaces.

### New Features

- Added comprehensive tutorial section for Flair NLP embedding extraction and regression analysis
- Introduced Docker support with RStudio Server integration
- Enhanced documentation with detailed usage examples

## Installation Guide

### R Package Installation
```R
# Install from GitHub
remotes::install_github("davidycliao/flaiR")
```

### Docker Installation & Usage

#### Intel/AMD Processors:

```bash
# Pull and run
docker pull ghcr.io/davidycliao/flair:latest
docker run -p 8787:8787 ghcr.io/davidycliao/flair:latest
```

#### Apple Silicon (M1/M2 Mac):
```bash
# Pull and run with platform specification
docker pull --platform linux/amd64 ghcr.io/davidycliao/flair:latest
docker run --platform linux/amd64 -p 8787:8787 ghcr.io/davidycliao/flair:latest
```

__Access RStudio Server:__
- Open browser: http://localhost:8787
- Username: rstudio
- Password: rstudio123


### Function Optimizations
- Unified POS tagging with streamlined interface: combined `get_pos()` functions
- Consolidated NER functionality into single `get_entities()` function
- Improved code performance and reliability

### Code Cleanup
- Removed deprecated sentiment analysis functions
- Simplified API for better usability
- Enhanced error handling and feedback

## Technical Notes
- Release Date: 2024-12-30
- Version: 0.0.7
- Environment: Python 3.9+, R 4.0+
- Docker: Integrated RStudio Server with pre-configured Python environment
- M1/M2 Mac Support: Compatible through Rosetta 2
- Dependencies: numpy 1.26.4, scipy 1.12.0 for optimal compatibility


</div>


# flaiR 0.0.6 (2023-10-29)

<div style="text-align: justify">

* The __flair__ in {`flaiR`} was renamed from `flair()` to `import_flair()` to avoid overlapping with conventional practice `import flair` in Python.

* __install_python_package()__ and __uninstall_python_package()__ are new functions to install and uninstall Python packages using pip in the environment used by your flaiR package.

* Add new training data from grandstanding training data from Ju Yeon Park's paper.

* `zzz.R` is a revised code that proceeds through three steps. First, when installing and loading the package, {flaiR} utilizes the system's environment tool and undergoes three evaluation stages. Initially, {flaiR} requires at least Python 3 to be installed on your device. If Python 3 is not available, you will be unable to install {flaiR} successfully. Once this requirement is met, the system then checks for the appropriate versions of PyTorch and Flair. The primary focus here is on Flair. If it is not already installed, you will see a message indicating that 'Flair is being installed from Python'. This process represents a new format for loading the Python environment used by your flaiR package.

* Add example datasets (`cc_muller` and `hatespeech_zh_tw`) for tutorials and documentation.


</div>



# flaiR 0.0.5 (2023-10-01)

<div style="text-align: justify">

* Added more tests to monitor function operation. 

* Added wrapped functions integrating Python code.

* Created a function for coloring entities.

* Provided some tutorials for interacting with R and Python using Flair.

* Notice that Python 3.x and flair may fail to install Python dependencies on windows-latest due to potential compatibility issues with the latest Python versions on Windows. To fix this, I modified the Python version in your actions/setup-python@v2 step to use Python 3.9 or a lower version. 

* Added two new example datasets for tutorials and documentation.


</div>

&nbsp;

-----

# flaiR 0.0.3 (2023-09-10)

<div style="text-align: justify">

__Modifications Overview__

* Added `show.text_id` and `gc.active` parameters to `get_entities()`, `get_pos()`, and `get_sentiment()`.
  
* Enhanced batch processing with the introduction of `batch_size` in functions `get_entities_batch()`, `get_pos_batch()`, and `get_sentiment_batch()`. Introduced `device` parameter to specify computation device. 


__Introduction of New Parameters:__

  + show.text_id: When activated (TRUE), the actual text (labeled 'text_id') from which the entity was derived will be appended in the resulting dataset. Although enriching the output for validation and traceability, users should be cautious, as this might inflate the output size. By default, this option remains deactivated (FALSE). For context, previously, the 'text_id' was intrinsically generated, potentially elevating R's memory consumption.

  + gc.active: Activating this (TRUE) will trigger the garbage collector post-text processing. This action aids in memory optimization by relinquishing unallocated memory spaces, a crucial step, particularly when processing an extensive text dataset. While the default is set to FALSE, users managing larger texts should consider setting gc.active to TRUE. Though this action doesn't bolster computational efficiency, it does circumvent potential RStudio crashes.
    
__Batch Processing Enhancement:__

The inception of the batch_size parameter (defaulted at 5) in the get_entities_batch(), get_pos_batch(), and get_sentiment_batch() augments their batch processing capabilities. This addition led to the creation of an internal function named process_batch to proficiently manage each text batch and the linked doc_ids. The core functionality has been adapted to segregate the texts and doc_ids into specific batches, subsequently processed via the process_batch function, with the final results amalgamated seamlessly.

  + device: A descriptive character string pinpointing the computation device. Users can opt for "cpu" or a GPU device number in string format. For instance, representing the primary GPU as 0. When a GPU device number is furnished, the system will endeavor to harness that specific GPU, with "cpu" as the default setting.
    
  + batch_size: An integer specifying the size of each batch. Default is 5.

</div>

&nbsp;

-----


# flaiR 0.0.1 (development version)

<div style="text-align: justify">

* The features in flaiR currently include part-of-speech tagging, sentiment tagging, and named entity recognition tagging.  flaiR requires Python version 3.7  or higher to operate concurrently.

* create_flair_env(): A function to install the Flair Python library using the `reticulate` R package, which is automatically generated.

</div>

