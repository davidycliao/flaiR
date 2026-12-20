# Package load, unload and attach. These tests never start Python:
# reticulate::py_available() and py_require() are mocked.

local_onload_mocks <- function(python_running = FALSE, ephemeral = FALSE,
                               py_require_warning = NULL, .env = parent.frame()) {
  calls <- new.env(parent = emptyenv())
  calls$py_require <- list()
  local_mocked_bindings(
    py_require = function(packages, python_version, ...) {
      calls$py_require[[length(calls$py_require) + 1L]] <-
        list(packages = packages, python_version = python_version)
      if (!is.null(py_require_warning)) warning(py_require_warning, call. = FALSE)
      invisible(NULL)
    },
    py_available = function(initialize = FALSE) python_running,
    # Only the running Python is queried; loading must never start one.
    py_config = function(...) {
      if (!python_running) stop("Loading must not initialize Python")
      list(ephemeral = ephemeral)
    },
    import = function(...) stop("Loading must not import Python"),
    .package = "reticulate", .env = .env
  )
  local_mocked_bindings(is_docker = function() FALSE, .package = "flaiR", .env = .env)
  calls
}

test_that("loading keeps environment variables and options the user already set", {
  local_flair_load_state()
  local_flair_envvars(OMP_NUM_THREADS = "4", MKL_NUM_THREADS = "2",
                      KMP_DUPLICATE_LIB_OK = "FALSE", PYTORCH_ENABLE_MPS_FALLBACK = "0",
                      FLAIR_PYTHON_PROFILE = NA)
  local_flair_options(reticulate.prompt = TRUE, flaiR.python_profile = NULL)
  .pkgenv$session_defaults <- NULL
  local_onload_mocks()

  .onLoad(NULL, "flaiR")
  expect_identical(Sys.getenv("OMP_NUM_THREADS"), "4")
  expect_identical(Sys.getenv("MKL_NUM_THREADS"), "2")
  expect_identical(Sys.getenv("KMP_DUPLICATE_LIB_OK"), "FALSE")
  expect_identical(Sys.getenv("PYTORCH_ENABLE_MPS_FALLBACK"), "0")
  expect_true(getOption("reticulate.prompt"))
  expect_length(.pkgenv$session_defaults$options, 0L)

  .flair_restore_session_defaults()
  expect_identical(Sys.getenv("OMP_NUM_THREADS"), "4")
  expect_identical(Sys.getenv("KMP_DUPLICATE_LIB_OK"), "FALSE")
  expect_true(getOption("reticulate.prompt"))
})

test_that("unloading restores only the settings flaiR made and nobody changed", {
  local_flair_load_state()
  unset <- as.list(rep(NA, length(.flair_load_envvars)))
  names(unset) <- .flair_load_envvars
  do.call(local_flair_envvars, c(unset, list(FLAIR_PYTHON_PROFILE = NA)))
  local_flair_options(reticulate.prompt = NULL, flaiR.python_profile = NULL)
  .pkgenv$session_defaults <- NULL
  local_onload_mocks()

  .onLoad(NULL, "flaiR")
  expect_identical(Sys.getenv("KMP_DUPLICATE_LIB_OK"), "TRUE")
  expect_false(getOption("reticulate.prompt"))
  expect_true("KMP_DUPLICATE_LIB_OK" %in% names(.pkgenv$session_defaults$envvars))
  if (identical(Sys.info()[["sysname"]], "Darwin")) {
    expect_identical(Sys.getenv("OMP_NUM_THREADS"), "1")
    expect_identical(Sys.getenv("MKL_NUM_THREADS"), "1")
  }

  # A value the user changes after loading is kept.
  Sys.setenv(KMP_DUPLICATE_LIB_OK = "user-choice")
  .flair_restore_session_defaults()
  expect_identical(Sys.getenv("KMP_DUPLICATE_LIB_OK"), "user-choice")
  expect_null(getOption("reticulate.prompt"))
  if (identical(Sys.info()[["sysname"]], "Darwin")) {
    expect_identical(Sys.getenv("OMP_NUM_THREADS", unset = NA), NA_character_)
  }
  expect_length(.pkgenv$session_defaults$envvars, 0L)

  # reticulate.prompt is reset only while it still holds flaiR's value.
  Sys.unsetenv("KMP_DUPLICATE_LIB_OK")
  .onLoad(NULL, "flaiR")
  options(reticulate.prompt = TRUE)
  .onUnload(NULL)
  expect_true(getOption("reticulate.prompt"))
  expect_identical(Sys.getenv("KMP_DUPLICATE_LIB_OK", unset = NA), NA_character_)
})

test_that("loading declares requirements unless a Python other than the managed one is running", {
  local_flair_load_state()
  local_flair_envvars(FLAIR_PYTHON_PROFILE = NA)
  local_flair_options(flaiR.python_profile = NULL)
  calls <- local_onload_mocks(python_running = FALSE)
  .onLoad(NULL, "flaiR")
  expect_length(calls$py_require, 1L)
  expect_true(.pkgenv$requirements_declared)
  expect_length(.pkgenv$startup_notes, 0L)

  calls <- local_onload_mocks(python_running = TRUE)
  .onLoad(NULL, "flaiR")
  expect_length(calls$py_require, 0L)
  expect_false(.pkgenv$requirements_declared)
  expect_match(.pkgenv$startup_notes, "Python was initialized before flaiR was loaded",
               fixed = TRUE, all = FALSE)

  # reticulate adds requirements to its running managed environment.
  calls <- local_onload_mocks(python_running = TRUE, ephemeral = TRUE)
  .onLoad(NULL, "flaiR")
  expect_length(calls$py_require, 1L)
  expect_true(.pkgenv$requirements_declared)
  expect_length(.pkgenv$startup_notes, 0L)

  # ... and warns when it cannot, e.g. for an unsupported Python version.
  calls <- local_onload_mocks(python_running = TRUE, ephemeral = TRUE,
                              py_require_warning = "Python version requirements cannot be changed")
  expect_warning(.onLoad(NULL, "flaiR"), "cannot be changed", fixed = TRUE)
  expect_length(calls$py_require, 1L)
  expect_false(.pkgenv$requirements_declared)
})

test_that("an invalid profile setting falls back to auto at load but still errors later", {
  local_flair_load_state()
  local_mocked_bindings(.flair_is_macos_intel = function() FALSE,
                        .flair_macos_older_than_modern = function() FALSE,
                        .package = "flaiR")
  auto <- .flair_python_profile("auto")

  local_flair_envvars(FLAIR_PYTHON_PROFILE = "Legacy")
  local_flair_options(flaiR.python_profile = NULL)
  calls <- local_onload_mocks()
  expect_no_error(.onLoad(NULL, "flaiR"))
  expect_identical(calls$py_require[[1L]]$packages,
                   .flair_python_requirements(profile = auto$name))
  expect_identical(calls$py_require[[1L]]$python_version, auto$python_version)
  expect_match(.pkgenv$startup_notes,
               'environment variable FLAIR_PYTHON_PROFILE is "Legacy"', fixed = TRUE,
               all = FALSE)
  expect_match(capture_messages(.onAttach(NULL, "flaiR")), "FLAIR_PYTHON_PROFILE",
               fixed = TRUE, all = FALSE)

  local_mocked_bindings(py_install = function(...) stop("Installer must not be called"),
                        .package = "reticulate")
  expect_error(install_flair(),
               'environment variable FLAIR_PYTHON_PROFILE is "Legacy"', fixed = TRUE)
  expect_error(install_flair(profile = "typo"), "profile must be one of", fixed = TRUE)

  local_flair_options(flaiR.python_profile = "typo")
  calls <- local_onload_mocks()
  expect_no_error(.onLoad(NULL, "flaiR"))
  expect_identical(calls$py_require[[1L]]$packages,
                   .flair_python_requirements(profile = auto$name))
  expect_match(.pkgenv$startup_notes, 'option flaiR.python_profile is "typo"',
               fixed = TRUE, all = FALSE)
})

test_that("attaching shows startup notes and never starts Python", {
  local_flair_load_state()
  discovery <- local_flair_discovery()
  local_mocked_bindings(py_available = function(initialize = FALSE) FALSE,
                        py_config = function(...) stop("Attaching must not initialize Python"),
                        .package = "reticulate")
  .pkgenv$startup_notes <- "flaiR: a startup note"
  messages <- capture_messages(.onAttach(NULL, "flaiR"))
  expect_match(messages, "a startup note", fixed = TRUE, all = FALSE)
  expect_match(messages, "managed environment on first use", fixed = TRUE, all = FALSE)
})

# Startup message: which Python reticulate will use ----------------------------

local_startup_prediction <- function(.env = parent.frame()) {
  discovery <- local_flair_discovery(.env)
  local_mocked_bindings(py_available = function(initialize = FALSE) FALSE,
                        py_config = function(...) stop("Prediction must not start Python"),
                        .package = "reticulate", .env = .env)
  discovery
}

test_that("the startup message describes the managed environment and the opt-out", {
  local_startup_prediction()
  expect_identical(.flair_predict_python_selection()$kind, "managed")
  expect_match(.flair_startup_selection_message(),
               "prepared in its managed environment on first use", fixed = TRUE)

  local_flair_envvars(RETICULATE_USE_MANAGED_VENV = "no")
  expect_identical(.flair_predict_python_selection()$kind, "fallback")
  expect_match(.flair_startup_selection_message(), "opts out", fixed = TRUE)
})

test_that("an active VIRTUAL_ENV is named unless the managed environment is requested", {
  discovery <- local_startup_prediction()
  venv <- make_fake_virtualenv(file.path(discovery$root, "active-venv"))
  local_flair_envvars(VIRTUAL_ENV = venv)
  message <- .flair_startup_selection_message()
  expect_match(message, venv, fixed = TRUE)
  expect_match(message, "VIRTUAL_ENV names an active virtual environment", fixed = TRUE)
  expect_match(message, 'RETICULATE_USE_MANAGED_VENV = "yes"', fixed = TRUE)

  local_flair_envvars(RETICULATE_USE_MANAGED_VENV = "yes")
  expect_identical(.flair_predict_python_selection()$kind, "managed")
  expect_match(.flair_startup_selection_message(), "managed environment on first use",
               fixed = TRUE)
})

test_that("a project .venv, an r-flair environment and r-reticulate are predicted", {
  discovery <- local_startup_prediction()
  make_fake_virtualenv(file.path(discovery$virtualenvs, "r-reticulate"))
  selection <- .flair_predict_python_selection()
  expect_identical(selection$kind, "r-reticulate")
  expect_match(.flair_startup_selection_message(), "r-reticulate virtualenv exists",
               fixed = TRUE)

  dir.create(file.path(discovery$virtualenvs, "r-flair"))
  selection <- .flair_predict_python_selection()
  expect_identical(selection$kind, "named")
  expect_match(.flair_startup_selection_message(),
               "an environment named 'r-flair' exists", fixed = TRUE)

  make_fake_virtualenv(file.path(discovery$wd, ".venv"))
  selection <- .flair_predict_python_selection()
  expect_identical(selection$kind, "project")
  expect_match(.flair_startup_selection_message(),
               "a virtual environment in the working directory", fixed = TRUE)
})

test_that("a conda r-flair environment is found without running conda", {
  discovery <- local_startup_prediction()
  conda_env <- file.path(discovery$miniconda, "envs", "r-flair")
  dir.create(conda_env, recursive = TRUE)
  selection <- .flair_predict_python_selection()
  expect_identical(selection$kind, "named")
  expect_identical(selection$path, normalizePath(conda_env, winslash = "/"))
})

test_that("a conda r-flair environment in ~/.conda/environments.txt is found", {
  discovery <- local_startup_prediction()
  # R on Windows expands "~" from R_USER, read at startup, so the temporary HOME
  # only redirects "~" on other platforms.
  skip_if_not(identical(normalizePath(path.expand("~"), winslash = "/"), discovery$home),
              "'~' does not follow HOME on this platform")
  other <- file.path(discovery$root, "elsewhere", "envs", "r-flair")
  dir.create(other, recursive = TRUE)
  dir.create(file.path(discovery$home, ".conda"))
  writeLines(other, file.path(discovery$home, ".conda", "environments.txt"))
  expect_identical(.flair_predict_python_selection()$path,
                   normalizePath(other, winslash = "/"))
})

test_that("RETICULATE_PYTHON and RETICULATE_PYTHON_ENV take priority", {
  local_startup_prediction()
  local_flair_envvars(RETICULATE_PYTHON_ENV = "chosen-env")
  expect_identical(.flair_predict_python_selection()$kind, "RETICULATE_PYTHON_ENV")
  local_flair_envvars(RETICULATE_PYTHON = "/selected/python")
  message <- .flair_startup_selection_message()
  expect_match(message, "/selected/python", fixed = TRUE)
  expect_match(message, "RETICULATE_PYTHON points to this interpreter", fixed = TRUE)
  local_flair_envvars(RETICULATE_PYTHON = "managed")
  expect_identical(.flair_predict_python_selection()$kind, "managed")
})

# Explaining an initialized interpreter ----------------------------------------

test_that("py_config()$forced values map to a selection reason and fix", {
  discovery <- local_flair_discovery()
  selection <- function(forced, python = "/env/bin/python", ephemeral = FALSE) {
    .flair_python_selection(list(forced = forced, python = python, ephemeral = ephemeral))
  }
  expect_identical(selection("VIRTUAL_ENV")$kind, "VIRTUAL_ENV")
  expect_match(selection("VIRTUAL_ENV")$fix, 'Sys.unsetenv("VIRTUAL_ENV")', fixed = TRUE)
  expect_identical(selection("py_require()")$kind, "managed")
  expect_identical(selection(NULL, ephemeral = TRUE)$kind, "managed")
  expect_identical(selection('import("flair")')$kind, "named")
  expect_match(selection('import("flair")')$reason, "'r-flair'", fixed = TRUE)
  expect_identical(
    selection("'./.venv' existing in the current working directory")$kind, "project"
  )
  expect_identical(selection("RETICULATE_PYTHON")$kind, "RETICULATE_PYTHON")
  expect_identical(selection("use_python() function")$kind, "use_python")
  expect_identical(selection("Poetry")$kind, "project_tool")
  expect_identical(selection(NULL)$kind, "fallback")
  r_reticulate <- file.path(discovery$virtualenvs, "r-reticulate", "bin", "python")
  expect_identical(selection(NULL, python = r_reticulate)$kind, "r-reticulate")
  other <- selection("something new")
  expect_identical(other$kind, "other")
  expect_match(other$reason, "reticulate reports: something new", fixed = TRUE)
})

test_that("failure messages name the selected Python, the reason and the fix", {
  local_flair_load_state()
  chosen <- .flair_python_selection(list(forced = "VIRTUAL_ENV", python = "/venv/bin/python"))
  message <- .flair_environment_failure_message("Something failed", "modern", chosen)
  expect_match(message, "Something failed", fixed = TRUE)
  expect_match(message, "Selected Python: /venv/bin/python. Reason: VIRTUAL_ENV", fixed = TRUE)
  expect_match(message, chosen$fix, fixed = TRUE)
  expect_match(message, 'profile = "modern"', fixed = TRUE)

  managed <- .flair_python_selection(list(forced = "py_require()", python = "/uv/python"))
  .pkgenv$requirements_declared <- FALSE
  expect_match(.flair_environment_failure_message("x", "modern", managed),
               "Python was initialized before flaiR was loaded", fixed = TRUE)
  .pkgenv$requirements_declared <- TRUE
  expect_false(grepl("Python was initialized before flaiR was loaded",
                     .flair_environment_failure_message("x", "modern", managed),
                     fixed = TRUE))
})
