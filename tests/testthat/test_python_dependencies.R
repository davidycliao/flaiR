test_that("the shipped Python requirements include the supported Flair release", {
  requirements <- .flair_python_requirements()

  expect_true(length(requirements) > 1L)
  expect_true(all(nzchar(requirements)))
  expect_true("flair[word-embeddings]==0.15.1" %in% requirements)

  package_names <- sub("[<>=!~\\[].*$", "", requirements)
  conditional <- grepl(";", requirements, fixed = TRUE)
  # A package may have distinct PEP 508 branches for different Python versions.
  # The resolver matrix and environment checks validate the active branch.
  expect_equal(anyDuplicated(tolower(package_names[!conditional])), 0L)
  expect_equal(anyDuplicated(requirements), 0L)
  expect_length(intersect(tolower(package_names[conditional]),
                          tolower(package_names[!conditional])), 0L)
})

test_that("an in-range Flair override preserves all other requirements", {
  defaults <- .flair_python_requirements()
  requirements <- .flair_python_requirements(flair_version = "0.15.2")
  is_flair <- grepl("^flair(?:\\[.*\\])?[<>=]", defaults, perl = TRUE)
  overridden_flair <- grepl("^flair(?:\\[.*\\])?[<>=]", requirements, perl = TRUE)

  expect_true("flair[word-embeddings]==0.15.2" %in% requirements)
  expect_setequal(requirements[!overridden_flair], defaults[!is_flair])
  expect_error(.flair_python_requirements(flair_version = "0.11.3"))
  expect_error(.flair_python_requirements(flair_version = "0.15.0"))
  expect_error(.flair_python_requirements(flair_version = "1.0.0"))
  expect_error(.flair_python_requirements(flair_version = "not-a-version"))
})

test_that("installation resolves all dependencies in one isolated transaction", {
  calls <- list()
  local_mocked_bindings(
    py_install = function(...) {
      calls[[length(calls) + 1L]] <<- list(...)
      invisible(NULL)
    },
    py_config = function(...) stop("Python must not initialize during installation"),
    import = function(...) stop("Python must not import during installation"),
    .package = "reticulate"
  )

  result <- suppressMessages(install_flair())

  expect_identical(result, "r-flair")
  expect_length(calls, 1L)
  expect_equal(calls[[1L]]$packages, .flair_python_requirements())
  expect_identical(calls[[1L]]$envname, "r-flair")
  expect_identical(calls[[1L]]$python_version, "3.11")
  expect_true(calls[[1L]]$pip)
  expect_false("--force-reinstall" %in% calls[[1L]]$pip_options)
})

test_that("installation forwards the requested environment and pip options", {
  calls <- list()
  local_mocked_bindings(
    py_install = function(...) {
      calls[[length(calls) + 1L]] <<- list(...)
      invisible(NULL)
    },
    py_config = function(...) stop("Python must not initialize during installation"),
    import = function(...) stop("Python must not import during installation"),
    .package = "reticulate"
  )
  options <- c("--only-binary=:all:", "--index-url=https://packages.example.test/simple")

  result <- suppressMessages(install_flair(
    force = TRUE,
    flair_version = "0.15.2",
    pip_options = options,
    envname = "custom-flair",
    python_version = "3.12"
  ))

  expect_identical(result, "custom-flair")
  expect_length(calls, 1L)
  expect_identical(calls[[1L]]$envname, "custom-flair")
  expect_identical(calls[[1L]]$python_version, "3.12")
  expect_true(all(options %in% calls[[1L]]$pip_options))
  expect_true("--force-reinstall" %in% calls[[1L]]$pip_options)
  expect_true("flair[word-embeddings]==0.15.2" %in% calls[[1L]]$packages)
})

test_that("a failed Python dependency installation remains an R error", {
  local_mocked_bindings(
    py_install = function(...) stop("dependency resolver rejected the requirements"),
    py_config = function(...) stop("Python must not initialize during installation"),
    .package = "reticulate"
  )

  expect_error(
    suppressMessages(install_flair()),
    "dependency resolver rejected the requirements",
    fixed = TRUE
  )
})

test_that("forced installation preserves repeated pip option flags and order", {
  calls <- list()
  local_mocked_bindings(
    py_install = function(...) {
      calls[[length(calls) + 1L]] <<- list(...)
      invisible(NULL)
    },
    .package = "reticulate"
  )
  options <- c("--extra-index-url", "https://one.example.test/simple",
               "--extra-index-url", "https://two.example.test/simple")
  suppressMessages(install_flair(force = TRUE, pip_options = options))
  expect_identical(calls[[1L]]$pip_options, c(options, "--force-reinstall"))

  already_forced <- c(options, "--force-reinstall")
  suppressMessages(install_flair(force = TRUE, pip_options = already_forced))
  expect_identical(calls[[2L]]$pip_options, already_forced)
})

test_that("unsupported requests fail before invoking the Python installer", {
  calls <- 0L
  local_mocked_bindings(
    py_install = function(...) {
      calls <<- calls + 1L
      invisible(NULL)
    },
    .package = "reticulate"
  )

  expect_error(suppressMessages(install_flair(flair_version = "0.11.3")))
  expect_error(suppressMessages(install_flair(python_version = "3.13")))
  expect_identical(calls, 0L)
})

test_that("attaching the package preserves the selected Python environment", {
  selected <- Sys.getenv("RETICULATE_PYTHON", unset = NA_character_)
  on.exit({
    if (is.na(selected)) {
      Sys.unsetenv("RETICULATE_PYTHON")
    } else {
      Sys.setenv(RETICULATE_PYTHON = selected)
    }
  }, add = TRUE)
  python <- file.path(tempdir(), "user-selected-python")
  Sys.setenv(RETICULATE_PYTHON = python)
  local_mocked_bindings(
    py_config = function(...) stop("Attaching must not initialize Python"),
    import = function(...) stop("Attaching must not import Python modules"),
    .package = "reticulate"
  )

  expect_no_error(suppressMessages(.onAttach(NULL, "flaiR")))
  expect_identical(Sys.getenv("RETICULATE_PYTHON"), python)
})
