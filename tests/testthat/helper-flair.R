# Shared helpers for the flaiR tests.
#
# Python and Flair
# ----------------
# Every test that reaches Python calls skip_if_no_flair() first. The helper
# never starts Python and never lets reticulate provision an environment:
#   * if Python is already running in this R process, it checks whether 'flair'
#     can be imported there;
#   * otherwise the tests run only when RETICULATE_PYTHON names an existing
#     interpreter in which `import flair` succeeds. That is checked in a
#     separate process, so a failed check leaves this R session untouched.
# To run these tests, set RETICULATE_PYTHON to a Python with Flair installed,
# for example ~/.virtualenvs/r-flair/bin/python. With
# FLAIR_TESTS_REQUIRE_PYTHON=true (used by the Python CI job), a missing or
# broken Flair is an error instead of a skip.
#
# Pretrained models
# -----------------
# Tests that need a pretrained model or embedding also call
# skip_if_flair_model_unavailable() (flair_test_model() does both and loads the
# model once per R process). They run only when the files are already in the
# Flair cache (FLAIR_CACHE_ROOT, or ~/.flair), or when FLAIR_TEST_DOWNLOAD=true
# allows a download and the machine is online.

.flair_test_state <- new.env(parent = emptyenv())
.flair_test_state$subprocess <- list()
.flair_test_state$models <- new.env(parent = emptyenv())

.flair_test_flag <- function(name) {
  tolower(Sys.getenv(name)) %in% c("true", "1", "yes")
}

# R prepends its own library paths at startup. On Linux, a system libpython
# can then shadow the library belonging to RETICULATE_PYTHON (notably 3.12 on
# Ubuntu 24.04). Match reticulate's discovery subprocesses by preferring the
# selected interpreter's lib directory, including a virtualenv's symlink target.
# Pass this only to the child; R's environment and LD_PRELOAD stay untouched.
.flair_test_python_env <- function(python) {
  if (!identical(Sys.info()[["sysname"]], "Linux")) return(character())
  interpreters <- c(python, normalizePath(python, mustWork = FALSE))
  libraries <- unique(file.path(dirname(dirname(interpreters)), "lib"))
  libraries <- libraries[dir.exists(libraries)]
  if (!length(libraries)) return(character())
  existing <- Sys.getenv("LD_LIBRARY_PATH")
  path <- paste(c(libraries, if (nzchar(existing)) existing), collapse = ":")
  paste0("LD_LIBRARY_PATH=", shQuote(path))
}

# Why Flair cannot be used in this process, or NULL when it can.
.flair_test_unavailable <- function() {
  if (reticulate::py_available(initialize = FALSE)) {
    if (is.null(.flair_test_state$in_process)) {
      .flair_test_state$in_process <- reticulate::py_module_available("flair")
    }
    if (isTRUE(.flair_test_state$in_process)) {
      return(NULL)
    }
    return("Python is running in this R session but cannot import 'flair'.")
  }
  python <- Sys.getenv("RETICULATE_PYTHON", unset = "")
  if (!nzchar(python) || identical(python, "managed")) {
    return(paste(
      "These tests need a Python interpreter with Flair installed. Set",
      "RETICULATE_PYTHON to it (for example ~/.virtualenvs/r-flair/bin/python)",
      "to run them."
    ))
  }
  python <- path.expand(python)
  if (!file.exists(python)) {
    return(paste0("RETICULATE_PYTHON (", python, ") does not exist."))
  }
  # Resolve the directory but retain the selected executable: different venvs
  # can symlink to the same starter while having different installed packages.
  key <- file.path(normalizePath(dirname(python), winslash = "/", mustWork = FALSE),
                   basename(python))
  probe <- .flair_test_state$subprocess[[key]]
  if (is.null(probe)) {
    probe <- tryCatch({
      output <- suppressWarnings(system2(
        python, c("-c", shQuote("import flair")),
        stdout = TRUE, stderr = TRUE, timeout = 600,
        env = .flair_test_python_env(python)
      ))
      status <- attr(output, "status")
      if (is.null(status)) status <- 0L
      list(status = as.integer(status), diagnostics = as.character(output))
    }, error = function(e) {
      list(status = NA_integer_, diagnostics = conditionMessage(e))
    })
    .flair_test_state$subprocess[[key]] <- probe
  }
  if (identical(probe$status, 0L)) return(NULL)
  detail <- if (is.na(probe$status)) "could not start" else
    paste("exit status", probe$status)
  paste(c(paste0("'import flair' fails in RETICULATE_PYTHON (", python,
                 "; ", detail, ")."), probe$diagnostics), collapse = "\n")
}

skip_if_no_flair <- function() {
  skip_on_cran()
  reason <- .flair_test_unavailable()
  if (is.null(reason)) {
    return(invisible(TRUE))
  }
  if (.flair_test_flag("FLAIR_TESTS_REQUIRE_PYTHON")) {
    stop("FLAIR_TESTS_REQUIRE_PYTHON is set, but ", reason, call. = FALSE)
  }
  skip(reason)
}

# Short model names that Flair 0.15.1 maps to Hugging Face repositories
# (flair/models/sequence_tagger_model.py) or to direct downloads
# (flair/models/text_classification_model.py).
.flair_test_hf_models <- c(
  "ner" = "flair/ner-english", "ner-fast" = "flair/ner-english-fast",
  "ner-ontonotes" = "flair/ner-english-ontonotes",
  "ner-ontonotes-fast" = "flair/ner-english-ontonotes-fast",
  "ner-large" = "flair/ner-english-large", "ner-multi" = "flair/ner-multi",
  "upos" = "flair/upos-english", "upos-fast" = "flair/upos-english-fast",
  "pos" = "flair/pos-english", "pos-fast" = "flair/pos-english-fast",
  "de-ner" = "flair/ner-german"
)
.flair_test_url_models <- c(
  "sentiment" = "sentiment-en-mix-distillbert_4.pt",
  "en-sentiment" = "sentiment-en-mix-distillbert_4.pt",
  "sentiment-fast" = "sentiment-en-mix-ft-rnn_v8.pt"
)

# TRUE when Flair can load `name` from its cache without a download. Hugging
# Face models are resolved the way huggingface_hub does offline: refs/main
# names the snapshot that holds pytorch_model.bin.
flair_model_cached <- function(name) {
  cache <- .flair_cache_dir()
  if (name %in% names(.flair_test_url_models)) {
    return(file.exists(file.path(cache, "models", .flair_test_url_models[[name]])))
  }
  repo <- if (name %in% names(.flair_test_hf_models)) .flair_test_hf_models[[name]] else name
  folder <- sub("^[^/]*/", "", repo)
  hub <- file.path(cache, "models", folder,
                   paste0("models--", gsub("/", "--", repo, fixed = TRUE)))
  ref <- file.path(hub, "refs", "main")
  if (!file.exists(ref)) {
    return(FALSE)
  }
  commit <- trimws(readLines(ref, n = 1L, warn = FALSE))
  length(commit) == 1L &&
    file.exists(file.path(hub, "snapshots", commit, "pytorch_model.bin"))
}

flair_embeddings_cached <- function(files) {
  all(file.exists(file.path(.flair_cache_dir(), "embeddings", files)))
}

# Skip unless a model is cached, or a download is allowed and possible.
skip_if_flair_model_unavailable <- function(name, cached = flair_model_cached(name)) {
  if (isTRUE(cached)) {
    return(invisible(TRUE))
  }
  what <- paste0("The Flair model or embedding '", name, "'")
  if (!.flair_test_flag("FLAIR_TEST_DOWNLOAD")) {
    skip(paste0(what, " is not in the Flair cache (", .flair_cache_dir(),
                "). Set FLAIR_TEST_DOWNLOAD=true to allow downloading it."))
  }
  if (.flair_test_flag("HF_HUB_OFFLINE")) {
    skip(paste0(what, " is not cached and HF_HUB_OFFLINE is set."))
  }
  host <- if (name %in% names(.flair_test_url_models)) "nlp.informatik.hu-berlin.de" else "huggingface.co"
  skip_if_offline(host)
  invisible(TRUE)
}

# Load a pretrained model once per R process, after the skip checks.
flair_test_model <- function(name, type = c("ner", "pos", "classifier")) {
  type <- match.arg(type)
  skip_if_no_flair()
  skip_if_flair_model_unavailable(name)
  key <- paste(type, name, sep = ":")
  if (!exists(key, envir = .flair_test_state$models, inherits = FALSE)) {
    model <- suppressMessages(switch(type,
      ner = load_tagger_ner(name, show_tags = FALSE),
      pos = load_tagger_pos(name, show_tags = FALSE),
      classifier = flair_models.TextClassifier()$load(name)
    ))
    assign(key, model, envir = .flair_test_state$models)
  }
  get(key, envir = .flair_test_state$models, inherits = FALSE)
}

# Local state helpers (withr is not a declared dependency) ---------------------

# Run `expr` when the calling test (or function) exits, like withr::defer().
flair_test_defer <- function(expr, envir = parent.frame()) {
  thunk <- as.call(list(function() expr))
  do.call(base::on.exit, list(thunk, TRUE, FALSE), envir = envir)
}

# Set environment variables for the calling test; NA unsets a variable.
local_flair_envvars <- function(..., .env = parent.frame()) {
  values <- list(...)
  old <- as.list(Sys.getenv(names(values), unset = NA_character_, names = TRUE))
  apply_values <- function(settings) {
    for (name in names(settings)) {
      value <- settings[[name]]
      if (is.null(value) || is.na(value)) {
        Sys.unsetenv(name)
      } else {
        do.call(Sys.setenv, structure(list(as.character(value)), names = name))
      }
    }
  }
  apply_values(values)
  flair_test_defer(apply_values(old), .env)
  invisible(old)
}

# Set options for the calling test; NULL removes an option.
local_flair_options <- function(..., .env = parent.frame()) {
  old <- options(...)
  flair_test_defer(options(old), .env)
  invisible(old)
}

local_flair_dir <- function(path, .env = parent.frame()) {
  old <- setwd(path)
  flair_test_defer(setwd(old), .env)
  invisible(old)
}

# A fresh empty directory that is removed when the calling test exits.
local_flair_tempdir <- function(.env = parent.frame()) {
  path <- tempfile("flair-test-")
  dir.create(path)
  flair_test_defer(unlink(path, recursive = TRUE), .env)
  normalizePath(path, winslash = "/")
}

# Variables and package state that .onLoad() changes.
.flair_load_envvars <- c(
  "KMP_DUPLICATE_LIB_OK", "PYTORCH_ENABLE_MPS_FALLBACK",
  "GRPC_PYTHON_BUILD_SYSTEM_OPENSSL", "GRPC_PYTHON_BUILD_SYSTEM_ZLIB",
  "OMP_NUM_THREADS", "MKL_NUM_THREADS", "PYTHONNOUSERSITE"
)

# Snapshot what .onLoad() can change and restore it when the test exits, so
# tests can call .onLoad() and .flair_restore_session_defaults() freely.
local_flair_load_state <- function(.env = parent.frame()) {
  fields <- c("initialized", "startup_notes", "requirements_declared",
              "session_defaults")
  saved <- mget(fields, envir = .pkgenv, ifnotfound = list(NULL))
  envvars <- as.list(Sys.getenv(c(.flair_load_envvars, "FLAIR_PYTHON_PROFILE"),
                                unset = NA_character_, names = TRUE))
  saved_options <- options()[c("reticulate.prompt", "flaiR.python_profile")]
  names(saved_options) <- c("reticulate.prompt", "flaiR.python_profile")
  flair_test_defer({
    for (field in fields) assign(field, saved[[field]], envir = .pkgenv)
    for (name in names(envvars)) {
      if (is.na(envvars[[name]])) Sys.unsetenv(name) else
        do.call(Sys.setenv, structure(list(envvars[[name]]), names = name))
    }
    options(saved_options)
  }, .env)
  invisible(NULL)
}

# Python discovery settings that reticulate reads, isolated from this machine:
# no selected interpreter, empty virtualenv and conda roots, and a temporary
# HOME (for ~/.conda/environments.txt) and working directory.
local_flair_discovery <- function(.env = parent.frame()) {
  root <- local_flair_tempdir(.env)
  dirs <- file.path(root, c("home", "virtualenvs", "miniconda", "wd"))
  for (dir in dirs) dir.create(dir)
  local_flair_envvars(
    RETICULATE_PYTHON = NA, RETICULATE_PYTHON_ENV = NA,
    RETICULATE_PYTHON_FALLBACK = NA, RETICULATE_USE_MANAGED_VENV = NA,
    VIRTUAL_ENV = NA, CONDA_EXE = NA,
    HOME = dirs[[1L]], WORKON_HOME = dirs[[2L]],
    RETICULATE_MINICONDA_PATH = dirs[[3L]], .env = .env
  )
  local_flair_dir(dirs[[4L]], .env)
  list(root = root, home = dirs[[1L]], virtualenvs = dirs[[2L]],
       miniconda = dirs[[3L]], wd = dirs[[4L]])
}

# A directory that reticulate recognises as a virtual environment.
make_fake_virtualenv <- function(path) {
  dir.create(path, recursive = TRUE, showWarnings = FALSE)
  writeLines("version = 3.11.9", file.path(path, "pyvenv.cfg"))
  normalizePath(path, winslash = "/")
}
