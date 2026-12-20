# Test the preflight itself without needing Python, Flair, or model downloads.
local_python_preflight_state <- function(.env = parent.frame()) {
  subprocess <- .flair_test_state$subprocess
  in_process <- .flair_test_state$in_process
  flair_test_defer({
    .flair_test_state$subprocess <- subprocess
    .flair_test_state$in_process <- in_process
  }, .env)
  .flair_test_state$subprocess <- list()
  .flair_test_state$in_process <- NULL
  local_mocked_bindings(
    py_available = function(initialize = FALSE) {
      if (!identical(initialize, FALSE)) stop("Preflight must not start Python")
      FALSE
    },
    py_module_available = function(...) stop("Preflight must not import Python"),
    import = function(...) stop("Preflight must not import Python"),
    py_config = function(...) stop("Preflight must not start Python"),
    .package = "reticulate", .env = .env
  )
}

test_that("without a selected Python, preflight never initializes or provisions one", {
  local_python_preflight_state()
  local_flair_envvars(RETICULATE_PYTHON = NA)
  expect_match(.flair_test_unavailable(), "Set RETICULATE_PYTHON", fixed = TRUE)
  Sys.setenv(RETICULATE_PYTHON = "managed")
  expect_match(.flair_test_unavailable(), "Set RETICULATE_PYTHON", fixed = TRUE)
  Sys.setenv(RETICULATE_PYTHON = file.path(local_flair_tempdir(), "missing-python"))
  expect_match(.flair_test_unavailable(), "does not exist", fixed = TRUE)
  expect_length(.flair_test_state$subprocess, 0L)
})

test_that("a failed preflight keeps child stdout, stderr, status and its cached result", {
  skip_on_os("windows")
  local_python_preflight_state()
  root <- local_flair_tempdir()
  python <- file.path(root, "python probe")
  count <- file.path(root, "calls")
  writeLines(c(
    "#!/bin/sh",
    paste("printf 'called\\n' >>", shQuote(count)),
    "printf 'preflight stdout\\n'",
    "printf 'loader failure from stderr\\n' >&2",
    "exit 29"
  ), python)
  Sys.chmod(python, "0755")
  local_flair_envvars(RETICULATE_PYTHON = python)
  before <- Sys.getenv(c("LD_LIBRARY_PATH", "LD_PRELOAD"), unset = NA_character_)

  reason <- .flair_test_unavailable()
  expect_match(reason, "exit status 29", fixed = TRUE)
  expect_match(reason, "preflight stdout", fixed = TRUE)
  expect_match(reason, "loader failure from stderr", fixed = TRUE)
  # Replacing the executable cannot change this interpreter's cached result.
  writeLines(c("#!/bin/sh", "exit 0"), python)
  expect_identical(.flair_test_unavailable(), reason)
  expect_identical(readLines(count), "called")
  expect_identical(Sys.getenv(names(before), unset = NA_character_), before)
})

test_that("virtualenvs sharing a starter have separate preflight caches", {
  skip_on_os("windows")
  local_python_preflight_state()
  root <- local_flair_tempdir()
  starter <- file.path(root, "starter")
  count <- file.path(root, "calls")
  writeLines(c(
    "#!/bin/sh",
    paste("printf 'called\\n' >>", shQuote(count)),
    'case "$0" in',
    '  */working/bin/python) exit 0 ;;',
    '  *) printf "selected virtualenv lacks Flair\\n" >&2; exit 17 ;;',
    "esac"
  ), starter)
  Sys.chmod(starter, "0755")
  working <- file.path(root, "working", "bin", "python")
  broken <- file.path(root, "broken", "bin", "python")
  dir.create(dirname(working), recursive = TRUE)
  dir.create(dirname(broken), recursive = TRUE)
  expect_true(file.symlink(starter, working))
  expect_true(file.symlink(starter, broken))
  expect_identical(normalizePath(working), normalizePath(broken))
  local_flair_envvars(RETICULATE_PYTHON = working)
  expect_null(.flair_test_unavailable())
  Sys.setenv(RETICULATE_PYTHON = broken)
  reason <- .flair_test_unavailable()
  expect_match(reason, "exit status 17", fixed = TRUE)
  expect_match(reason, "selected virtualenv lacks Flair", fixed = TRUE)
  Sys.setenv(RETICULATE_PYTHON = working)
  expect_null(.flair_test_unavailable())
  expect_length(.flair_test_state$subprocess, 2L)
  expect_length(readLines(count), 2L)
})

test_that("Linux preflight loads the selected Python's libraries before R's paths", {
  skip_if_not(identical(Sys.info()[["sysname"]], "Linux"))
  compiler <- Sys.which("cc")
  skip_if(!nzchar(compiler), "A C compiler is needed for the shared-library probe")
  local_python_preflight_state()
  root <- local_flair_tempdir()
  selected <- file.path(root, "selected python")
  target <- file.path(root, "base python")
  system <- file.path(root, "system libs")
  for (path in c(file.path(selected, "bin"), file.path(selected, "lib"),
                 file.path(target, "bin"), file.path(target, "lib"), system)) {
    dir.create(path, recursive = TRUE)
  }
  compile <- function(source, destination, arguments) {
    file <- tempfile(tmpdir = root, fileext = ".c")
    writeLines(source, file)
    output <- suppressWarnings(system2(
      compiler, c(shQuote(file), arguments, "-o", shQuote(destination)),
      stdout = TRUE, stderr = TRUE
    ))
    status <- attr(output, "status")
    if (!is.null(status) && status != 0L) stop(paste(output, collapse = "\n"))
  }
  library <- function(directory, label, success) {
    destination <- file.path(directory, "libflair_test_probe.so")
    compile(c(
      paste0('const char *probe_name(void) { return "', label, '"; }'),
      paste0("int probe_ok(void) { return ", as.integer(success), "; }")
    ), destination, c("-shared", "-fPIC"))
    destination
  }
  selected_library <- library(file.path(selected, "lib"), "selected prefix", TRUE)
  target_library <- library(file.path(target, "lib"), "symlink target prefix", TRUE)
  library(system, "wrong system library", FALSE)
  preload <- file.path(root, "preload.so")
  compile("void flair_preload_probe(void) {}", preload, c("-shared", "-fPIC"))
  executable <- file.path(target, "bin", "python")
  compile(c(
    "#include <stdio.h>",
    "#include <stdlib.h>",
    "const char *probe_name(void); int probe_ok(void);",
    'int main(void) { printf("%s\\n", probe_name());',
    'printf("LD_PRELOAD=%s\\n", getenv("LD_PRELOAD"));',
    'fprintf(stderr, "preflight loader probe\\n"); return probe_ok() ? 0 : 42; }'
  ), executable, c(shQuote(paste0("-L", file.path(target, "lib"))),
                    "-lflair_test_probe"))
  python <- file.path(selected, "bin", "python")
  expect_true(file.symlink(executable, python))
  local_flair_envvars(RETICULATE_PYTHON = python, LD_LIBRARY_PATH = system,
                      LD_PRELOAD = preload)
  before <- Sys.getenv(c("LD_LIBRARY_PATH", "LD_PRELOAD"), unset = NA_character_)
  # Prove the unprotected child really loads the incompatible system library.
  bare <- suppressWarnings(system2(python, stdout = TRUE, stderr = TRUE))
  expect_identical(attr(bare, "status"), 42L)
  expect_true("wrong system library" %in% bare)

  expect_null(.flair_test_unavailable())
  key <- file.path(normalizePath(dirname(python), winslash = "/"), basename(python))
  expect_true("selected prefix" %in% .flair_test_state$subprocess[[key]]$diagnostics)
  expect_true(paste0("LD_PRELOAD=", preload) %in%
                .flair_test_state$subprocess[[key]]$diagnostics)
  # A virtualenv with no libpython must also find its starter's library.
  unlink(selected_library)
  .flair_test_state$subprocess <- list()
  expect_null(.flair_test_unavailable())
  expect_true("symlink target prefix" %in% .flair_test_state$subprocess[[key]]$diagnostics)
  # Existing search paths remain available when neither prefix supplies it.
  unlink(target_library)
  .flair_test_state$subprocess <- list()
  reason <- .flair_test_unavailable()
  expect_match(reason, "exit status 42", fixed = TRUE)
  expect_match(reason, "wrong system library", fixed = TRUE)
  expect_match(reason, "preflight loader probe", fixed = TRUE)
  expect_identical(Sys.getenv(names(before), unset = NA_character_), before)
})
