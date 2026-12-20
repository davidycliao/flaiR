check_environment_fixture <- function(versions = c(
  flair = "0.15.1", torch = "2.2.2", transformers = "4.49.0",
  numpy = "1.26.4", scipy = "1.12.0", gensim = "4.4.0",
  sentencepiece = "0.2.1", ftfy = "6.3.1", tqdm = "4.67.3",
  conllu = "4.5.3", `scikit-learn` = "1.8.0"
), python = "3.11.9", reject = character(), fail_import = NULL,
   config_error = NULL, fail_message = NULL, marker_results = NULL,
   reject_specifications = character(), profile = "legacy",
   python_running = FALSE) {
  imports <- character()
  queried <- character()
  # The order of lazy registrations, py_config() and real imports
  events <- character()
  initialized <- .pkgenv$initialized
  on.exit(.pkgenv$initialized <- initialized, add = TRUE)
  local_mocked_bindings(
    py_available = function(initialize = FALSE) python_running,
    py_config = function(...) {
      events <<- c(events, "py_config")
      if (!is.null(config_error)) stop(config_error)
      list(python = "/test/python", version = python)
    },
    import = function(module, ..., delay_load = FALSE) {
      # check_flairenv() registers import("flair", delay_load = TRUE) so that
      # reticulate discovers Python as the NLP functions do; that module is
      # never loaded and is not an import.
      if (!isFALSE(delay_load)) {
        events <<- c(events, paste0("lazy:", module))
        return(list())
      }
      events <<- c(events, paste0("import:", module))
      imports <<- c(imports, module)
      if (identical(module, fail_import)) {
        if (!is.null(fail_message)) stop(fail_message)
        stop("binary import failed: ", module)
      }
      switch(module,
        "importlib.metadata" = list(version = function(name) {
          queried <<- c(queried, name)
          if (!name %in% names(versions)) stop("not installed")
          unname(versions[[name]])
        }),
        "packaging.requirements" = list(Requirement = function(specification) {
          name <- sub("[<>=!~\\[].*$", "", specification)
          marker <- if (grepl(";", specification, fixed = TRUE)) list(evaluate = function() {
            if (specification %in% names(marker_results)) {
              return(unname(marker_results[[specification]]))
            }
            TRUE
          }) else NULL
          list(name = name, marker = marker, specifier = list(contains = function(...) {
            !name %in% reject && !specification %in% reject_specifications
          }))
        }),
        "flair" = list(), "gensim.models" = list(),
        stop("Unexpected import: ", module)
      )
    }, .package = "reticulate"
  )
  result <- check_flairenv(profile = profile)
  list(result = result, imports = imports, queried = queried, events = events)
}

test_that("environment checks preserve their result schema when Flair is missing", {
  versions <- eval(formals(check_environment_fixture)$versions)
  versions <- versions[names(versions) != "flair"]
  check <- check_environment_fixture(versions)
  expect_false(check$result$status)
  expect_true("flair_version" %in% names(check$result))
  expect_null(check$result$flair_version)
  expect_length(check$result$unmet_requirements, 1L)
  expect_match(check$result$message, "flair[word-embeddings]==0.15.1 (not installed)",
               fixed = TRUE)
  expect_false("flair" %in% check$imports)
})

test_that("environment checks handle valid profiles and unsupported Python", {
  check <- check_environment_fixture()
  expect_true(check$result$status)
  expect_identical(check$result$flair_version, "0.15.1")
  expect_length(check$result$unmet_requirements, 0L)
  expect_true(all(c("flair", "gensim.models") %in% check$imports))
  check <- check_environment_fixture(python = "3.13.0")
  expect_false(check$result$status)
  expect_match(check$result$message, "Unsupported Python version", fixed = TRUE)
  expect_length(check$imports, 0L)
})

test_that("environment checks report unmet dependencies and binary import errors", {
  check <- check_environment_fixture(reject = "numpy")
  expect_false(check$result$status)
  expect_match(check$result$message, "numpy>=1.26.4,<2", fixed = TRUE)
  expect_false("flair" %in% check$imports)
  for (module in c("flair", "gensim.models")) {
    check <- check_environment_fixture(fail_import = module)
    expect_false(check$result$status)
    expect_match(check$result$message, paste0("binary import failed: ", module),
                 fixed = TRUE)
  }
})

test_that("Python version validation rejects malformed and unsupported inputs", {
  for (version in c("3.9", "3.10.13", "3.11", "3.12.16")) {
    expect_true(check_python_version(version), info = version)
  }
  invalid <- list(NA_character_, character(), c("3.11", "3.12"), 3.11, NULL,
                  "3.11.not-a-version", "3.11.-9", "3.11.1.2", "3.8", "3.13", "4.1")
  for (version in invalid) expect_false(check_python_version(version))
})

test_that("unsupported installed Flair versions report the actual and expected versions", {
  for (flair_version in c("0.13.1", "0.15.0", "0.16.0")) {
    versions <- eval(formals(check_environment_fixture)$versions)
    versions[["flair"]] <- flair_version
    check <- check_environment_fixture(versions)
    expect_false(check$result$status)
    expect_identical(check$result$flair_version, flair_version)
    expect_identical(check$result$versions$flair, flair_version)
    expect_match(check$result$message, paste0("Unsupported installed Flair version: ", flair_version), fixed = TRUE)
    expect_match(check$result$message, "flair[word-embeddings]==0.15.1", fixed = TRUE)
    expect_match(check$result$unmet_requirements, paste0("installed: ", flair_version), fixed = TRUE)
    expect_match(check$result$message, "install_flair(envname", fixed = TRUE)
    expect_match(check$result$message, "Restart R", fixed = TRUE)
    expect_false("flair" %in% check$imports)
  }
})

test_that("missing and incompatible dependencies include an isolated environment repair path", {
  versions <- eval(formals(check_environment_fixture)$versions)
  versions <- versions[names(versions) != "gensim"]
  for (check in list(check_environment_fixture(versions),
                     check_environment_fixture(reject = "numpy"))) {
    expect_false(check$result$status)
    expect_match(check$result$message, "Unmet Python requirements:", fixed = TRUE)
    expect_match(check$result$message, 'install_flair(envname = "r-flair-clean"', fixed = TRUE)
    expect_match(check$result$message, 'use_virtualenv("r-flair-clean", required = TRUE)', fixed = TRUE)
    expect_match(check$result$message, "before the first Python call", fixed = TRUE)
  }
})

test_that("architecture and shared library failures retain their original cause", {
  architecture_error <- "dlopen(libpython): incompatible architecture (have x86_64, need arm64)"
  check <- check_environment_fixture(config_error = architecture_error)
  expect_false(check$result$status)
  expect_match(check$result$message, architecture_error, fixed = TRUE)
  expect_match(check$result$message, paste0("R architecture: ", R.version$arch), fixed = TRUE)
  expect_match(check$result$message, "same architecture as R", fixed = TRUE)
  expect_match(check$result$message, "Restart R", fixed = TRUE)
  expect_length(check$imports, 0L)

  for (cause in c("ImportError: DLL load failed while importing _C: module could not be found",
                  "ImportError: undefined symbol: _PyFloat_Type")) {
    check <- check_environment_fixture(fail_import = "flair", fail_message = cause)
    expect_false(check$result$status)
    expect_match(check$result$message, cause, fixed = TRUE)
    expect_match(check$result$message, "missing library or symbol", fixed = TRUE)
    expect_identical(check$result$path, "/test/python")
    expect_identical(check$result$flair_version, "0.15.1")
  }
})

test_that("missing Python and missing packaging errors give actionable diagnostics", {
  cause <- "Python specified in RETICULATE_PYTHON (/missing/python) does not exist"
  check <- check_environment_fixture(config_error = cause)
  expect_false(check$result$status)
  expect_match(check$result$message, cause, fixed = TRUE)
  expect_match(check$result$message, "existing, supported Python interpreter", fixed = TRUE)
  expect_null(check$result$path)

  cause <- "ModuleNotFoundError: No module named 'packaging'"
  check <- check_environment_fixture(fail_import = "packaging.requirements", fail_message = cause)
  expect_false(check$result$status)
  expect_match(check$result$message, cause, fixed = TRUE)
  expect_match(check$result$message, "install_flair(envname", fixed = TRUE)
  expect_identical(check$result$path, "/test/python")
})

test_that("an initialized interpreter is diagnosed without changing the requested environment", {
  previous <- Sys.getenv("RETICULATE_PYTHON", unset = NA_character_)
  on.exit({
    if (is.na(previous)) Sys.unsetenv("RETICULATE_PYTHON") else
      Sys.setenv(RETICULATE_PYTHON = previous)
  }, add = TRUE)
  Sys.setenv(RETICULATE_PYTHON = "/requested/new/python")
  local_mocked_bindings(
    py_config = function(...) list(python = "/already/initialized/python", version = "3.13.0"),
    py_available = function(...) TRUE,
    use_python = function(...) stop("Diagnostics must not switch Python"),
    use_virtualenv = function(...) stop("Diagnostics must not switch Python"),
    .package = "reticulate"
  )
  result <- check_flairenv(profile = "legacy")
  expect_false(result$status)
  expect_identical(result$path, "/already/initialized/python")
  expect_match(result$message, "Unsupported Python version", fixed = TRUE)
  expect_match(result$message, "Restart R before changing an initialized Python environment", fixed = TRUE)
  expect_identical(Sys.getenv("RETICULATE_PYTHON"), "/requested/new/python")
})

test_that("package loading declares requirements without inspecting or switching Python", {
  local_flair_load_state()
  local_flair_envvars(RETICULATE_PYTHON = "/user/selected/python")
  declared <- NULL
  local_mocked_bindings(
    py_require = function(packages, python_version, ...) {
      declared <<- list(packages = packages, python_version = python_version)
      invisible(NULL)
    },
    # .onLoad() skips py_require() once a non-managed Python runs; an earlier
    # test in this process may have started one.
    py_available = function(initialize = FALSE) FALSE,
    py_config = function(...) stop("Loading must not initialize Python"),
    import = function(...) stop("Loading must not import Python"),
    use_python = function(...) stop("Loading must not switch Python"),
    use_virtualenv = function(...) stop("Loading must not switch Python"),
    .package = "reticulate"
  )
  local_mocked_bindings(is_docker = function() FALSE, .package = "flaiR")
  expect_no_error(.onLoad(NULL, "flaiR"))
  expect_identical(declared$packages, .flair_python_requirements())
  expect_identical(declared$python_version, .flair_python_profile()$python_version)
  expect_identical(Sys.getenv("RETICULATE_PYTHON"), "/user/selected/python")
})

test_that("only the active Python marker is checked for a version-specific dependency", {
  markers <- c("scikit-learn>=1.8; python_version>='3.11'",
               "scikit-learn>=1.7.2,<1.8; python_version=='3.10'",
               "scikit-learn>=1.6.1,<1.7; python_version<'3.10'")
  requirements <- c("flair[word-embeddings]==0.15.1", markers,
                    "never-installed>=1; python_version<'3.0'")
  local_mocked_bindings(.flair_python_requirements = function(...) requirements, .package = "flaiR")
  profiles <- list(c("3.11.9", "1.8.0"), c("3.10.13", "1.7.2"), c("3.9.6", "1.6.1"))
  for (index in seq_along(profiles)) {
    marker_results <- setNames(rep(FALSE, 4L), requirements[-1L])
    marker_results[[markers[[index]]]] <- TRUE
    versions <- c(flair = "0.15.1", `scikit-learn` = profiles[[index]][[2L]])
    check <- check_environment_fixture(
      versions, python = profiles[[index]][[1L]], marker_results = marker_results,
      reject_specifications = requirements[-c(1L, index + 1L)]
    )
    expect_true(check$result$status)
    expect_identical(check$result$versions[["scikit-learn"]], profiles[[index]][[2L]])
    expect_equal(sum(check$queried == "scikit-learn"), 1L)
    expect_false("never-installed" %in% check$queried)
    expect_length(check$result$unmet_requirements, 0L)
  }
})

test_that("environment results expose and validate the effective dependency profile", {
  local_mocked_bindings(.flair_is_macos_intel = function() FALSE,
                        .flair_macos_older_than_modern = function() FALSE,
                        .package = "flaiR")
  versions <- eval(formals(check_environment_fixture)$versions)
  versions[["torch"]] <- "2.13.0"
  versions[["transformers"]] <- "4.51.3"
  modern <- check_environment_fixture(versions, profile = "modern")
  expect_true(modern$result$status)
  expect_identical(modern$result$profile, "modern")
  expect_identical(modern$result$python_requirement, ">=3.11,<3.13")
  modern <- check_environment_fixture(versions, profile = "modern", reject = "torch")
  expect_match(modern$result$message, "torch>=2.13,<2.14", fixed = TRUE)
  legacy <- check_environment_fixture(profile = "legacy", reject = "torch")
  expect_identical(legacy$result$profile, "legacy")
  expect_identical(legacy$result$python_requirement, ">=3.9,<3.13")
  expect_match(legacy$result$message, "torch>=2.2.2,<2.6", fixed = TRUE)
})

test_that("Python is discovered as the NLP functions discover it, before py_config()", {
  check <- check_environment_fixture(python_running = FALSE)
  expect_identical(check$events[1:2], c("lazy:flair", "py_config"))
  expect_true(check$result$status)
  # The lazy registration is not an import of Flair.
  expect_identical(sum(check$imports == "flair"), 1L)

  check <- check_environment_fixture(python_running = TRUE)
  expect_false("lazy:flair" %in% check$events)
  expect_identical(check$events[[1L]], "py_config")
})

test_that("a missing packaging module still lists every missing requirement", {
  versions <- eval(formals(check_environment_fixture)$versions)
  versions <- versions[!names(versions) %in% c("gensim", "conllu")]
  check <- check_environment_fixture(
    versions, fail_import = "packaging.requirements",
    fail_message = "ModuleNotFoundError: No module named 'packaging'"
  )
  expect_false(check$result$status)
  unmet <- check$result$unmet_requirements
  expect_match(unmet[[1L]], "packaging (cannot be imported: ModuleNotFoundError", fixed = TRUE)
  expect_true("gensim>=4.4,<5 (not installed)" %in% unmet)
  expect_true("conllu>=4.0,<7.0.0 (not installed)" %in% unmet)
  # Installed packages are still reported with their versions.
  expect_identical(check$result$versions$flair, "0.15.1")
  expect_false("flair" %in% check$imports)
})

test_that("simple python_version markers are evaluated without packaging", {
  spec <- function(marker) paste0("scikit-learn>=1.8; ", marker)
  expect_true(.flair_marker_applies(spec('python_version >= "3.11"'), "3.11.9"))
  expect_false(.flair_marker_applies(spec('python_version >= "3.11"'), "3.10.13"))
  expect_true(.flair_marker_applies(spec('python_version == "3.10"'), "3.10.13"))
  expect_false(.flair_marker_applies(spec('python_version == "3.10"'), "3.9.6"))
  expect_true(.flair_marker_applies(spec("python_version < '3.10'"), "3.9.6"))
  expect_false(.flair_marker_applies(spec("python_version < '3.10'"), "3.11.9"))
  expect_true(.flair_marker_applies(spec('python_version != "3.12"'), "3.11.9"))
  expect_true(.flair_marker_applies("numpy>=1.26.4,<3", "3.11.9"))
  # Markers that cannot be evaluated here are kept.
  expect_true(.flair_marker_applies(spec('sys_platform == "linux"'), "3.11.9"))
  expect_true(.flair_marker_applies(spec('python_version >= "3.11"'), "unknown"))
})

test_that("a legacy environment checked under the modern profile gets a profile hint", {
  local_mocked_bindings(.flair_is_macos_intel = function() FALSE,
                        .flair_macos_older_than_modern = function() FALSE,
                        .package = "flaiR")
  modern <- .flair_python_requirements(profile = "modern")
  modern_only <- modern[grepl("^(torch|transformers)", modern)]
  check <- check_environment_fixture(profile = "modern",
                                     reject_specifications = modern_only)
  expect_false(check$result$status)
  expect_match(check$result$message, "The installed packages match the legacy profile",
               fixed = TRUE)
  expect_match(check$result$message, "FLAIR_PYTHON_PROFILE=legacy", fixed = TRUE)

  # No hint when the packages do not satisfy the legacy profile either.
  check <- check_environment_fixture(profile = "modern", reject = "torch")
  expect_false(grepl("match the legacy profile", check$result$message, fixed = TRUE))
})

test_that("successful checks name the selected Python and the reason", {
  check <- check_environment_fixture()
  expect_match(check$result$message, "^Environment check successful\\. Selected Python: /test/python\\.")
  expect_type(check$result$selection, "character")
  expect_match(check$result$message, check$result$selection, fixed = TRUE)
})
