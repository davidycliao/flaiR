local_supported_profile_platform <- function(.env = parent.frame()) {
  local_mocked_bindings(.flair_is_macos_intel = function() FALSE,
                        .flair_macos_older_than_modern = function() FALSE,
                        .package = "flaiR", .env = .env)
  local_no_existing_environment(.env)
}

# An existing ~/.virtualenvs/r-flair on the test machine must not change what
# install_flair() does in these tests.
local_no_existing_environment <- function(.env = parent.frame()) {
  local_mocked_bindings(.flair_existing_env_python = function(...) NULL,
                        .package = "flaiR", .env = .env)
}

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
  local_supported_profile_platform()
  calls <- list()
  local_mocked_bindings(
    py_install = function(...) {
      call <- list(...)
      call$requirements_content <- readLines(call$requirements, warn = FALSE)
      calls[[length(calls) + 1L]] <<- call
      invisible(NULL)
    },
    py_config = function(...) stop("Python must not initialize during installation"),
    import = function(...) stop("Python must not import during installation"),
    .package = "reticulate"
  )

  result <- suppressMessages(install_flair())

  expect_identical(result, "r-flair")
  expect_length(calls, 1L)
  expect_null(calls[[1L]]$packages)
  expect_equal(calls[[1L]]$requirements_content, .flair_python_requirements())
  expect_false(file.exists(calls[[1L]]$requirements))
  expect_identical(calls[[1L]]$envname, "r-flair")
  expect_identical(calls[[1L]]$python_version, "3.11")
  expect_true(calls[[1L]]$pip)
  expect_false("--force-reinstall" %in% calls[[1L]]$pip_options)
})

test_that("installation forwards the requested environment and pip options", {
  local_supported_profile_platform()
  calls <- list()
  local_mocked_bindings(
    py_install = function(...) {
      call <- list(...)
      call$requirements_content <- readLines(call$requirements, warn = FALSE)
      calls[[length(calls) + 1L]] <<- call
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
  expect_true("flair[word-embeddings]==0.15.2" %in% calls[[1L]]$requirements_content)
})

test_that("a failed Python dependency installation remains an R error", {
  local_supported_profile_platform()
  requirements_file <- NULL
  local_mocked_bindings(
    py_install = function(...) {
      requirements_file <<- list(...)$requirements
      stop("dependency resolver rejected the requirements")
    },
    py_config = function(...) stop("Python must not initialize during installation"),
    .package = "reticulate"
  )

  expect_error(
    suppressMessages(install_flair()),
    "dependency resolver rejected the requirements",
    fixed = TRUE
  )
  expect_type(requirements_file, "character")
  expect_false(file.exists(requirements_file))
})

test_that("legacy installation preserves marker quotes in a temporary requirements file", {
  local_no_existing_environment()
  captured <- NULL
  local_mocked_bindings(
    py_install = function(...) {
      captured <<- list(...)
      captured$contents <<- readLines(captured$requirements, warn = FALSE)
    },
    .package = "reticulate"
  )
  flags <- c("--extra-index-url", "https://one.example.test/simple",
             "--extra-index-url", "https://two.example.test/simple")
  suppressMessages(install_flair(profile = "legacy", python_version = "3.10",
                                 force = TRUE, pip_options = flags))
  expect_null(captured$packages)
  expect_identical(captured$contents, .flair_python_requirements(profile = "legacy"))
  expect_true('scikit-learn>=1.8.0; python_version >= "3.11"' %in% captured$contents)
  expect_true('scikit-learn>=1.7.2,<1.8; python_version == "3.10"' %in% captured$contents)
  expect_true('scikit-learn>=1.6.1,<1.7; python_version < "3.10"' %in% captured$contents)
  expect_identical(captured$pip_options, c(flags, "--force-reinstall"))
  expect_false(file.exists(captured$requirements))
})

test_that("forced installation preserves repeated pip option flags and order", {
  local_supported_profile_platform()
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
  local_supported_profile_platform()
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
    py_available = function(initialize = FALSE) FALSE,
    py_config = function(...) stop("Attaching must not initialize Python"),
    import = function(...) stop("Attaching must not import Python modules"),
    .package = "reticulate"
  )

  messages <- capture_messages(.onAttach(NULL, "flaiR"))
  expect_match(messages, python, fixed = TRUE, all = FALSE)
  expect_identical(Sys.getenv("RETICULATE_PYTHON"), python)
})

test_that("an existing environment with an unsuitable Python stops the installation", {
  local_supported_profile_platform()
  existing <- NULL
  installs <- 0L
  local_mocked_bindings(.flair_existing_env_python = function(envname) existing,
                        .package = "flaiR")
  local_mocked_bindings(py_install = function(...) {
    installs <<- installs + 1L
    invisible(NULL)
  }, .package = "reticulate")
  local_flair_envvars(FLAIR_PYTHON_PROFILE = NA)
  local_flair_options(flaiR.python_profile = NULL)

  existing <- list(path = "/envs/r-flair", version = "3.13.1")
  expect_error(install_flair(), "already exists at /envs/r-flair and uses Python 3.13.1",
               fixed = TRUE)
  expect_error(install_flair(), 'virtualenv_remove("r-flair")', fixed = TRUE)

  existing <- list(path = "/envs/r-flair", version = "3.10.14")
  expect_error(install_flair(), 'To keep it, use profile = "legacy".', fixed = TRUE)

  existing <- list(path = "/envs/r-flair", version = "3.11.9")
  expect_error(install_flair(python_version = "3.12"),
               'python_version = "3.12" was requested', fixed = TRUE)
  expect_identical(installs, 0L)

  expect_no_error(suppressMessages(install_flair()))
  expect_no_error(suppressMessages(install_flair(python_version = "3.11")))
  existing <- list(path = "/envs/r-flair", version = NA_character_)
  expect_no_error(suppressMessages(install_flair(python_version = "3.12")))
  existing <- list(path = "/envs/r-flair", version = "3.10.14")
  expect_no_error(suppressMessages(install_flair(profile = "legacy")))
  expect_identical(installs, 4L)
})

test_that("the Python version of an existing environment is read from pyvenv.cfg", {
  root <- local_flair_tempdir()
  missing_python <- file.path(root, "bin", "python-missing")
  expect_identical(.flair_interpreter_version(missing_python, root), NA_character_)
  writeLines(c("home = /usr/bin", "version = 3.11.4"), file.path(root, "pyvenv.cfg"))
  expect_identical(.flair_interpreter_version(missing_python, root), "3.11.4")
  writeLines(c("home = /usr/bin", "version_info = 3.10.2.final.0"),
             file.path(root, "pyvenv.cfg"))
  expect_identical(.flair_interpreter_version(missing_python, root), "3.10.2")
  expect_null(.flair_existing_env_python(file.path(root, "no-such-environment")))
})

test_that("the final message explains how to keep a non-automatic profile", {
  local_supported_profile_platform()
  local_mocked_bindings(py_install = function(...) invisible(NULL), .package = "reticulate")
  local_flair_envvars(FLAIR_PYTHON_PROFILE = NA)
  local_flair_options(flaiR.python_profile = NULL)
  messages <- capture_messages(install_flair(profile = "legacy"))
  expect_match(messages, "FLAIR_PYTHON_PROFILE=legacy", fixed = TRUE, all = FALSE)
  expect_match(messages, 'options(flaiR.python_profile = "legacy")', fixed = TRUE, all = FALSE)
  messages <- capture_messages(install_flair(profile = "modern"))
  expect_match(messages, "is this platform's automatic choice", fixed = TRUE, all = FALSE)
  expect_false(any(grepl("FLAIR_PYTHON_PROFILE=", messages, fixed = TRUE)))
})

test_that("DESCRIPTION SystemRequirements match the shipped Python requirements", {
  # Dependabot updates inst/python/*.txt; this keeps DESCRIPTION in step.
  description <- utils::packageDescription("flaiR", fields = "SystemRequirements")
  description <- gsub("[[:space:]]+", " ", description)
  parts <- strsplit(description, "optional legacy profile:", fixed = TRUE)[[1L]]
  expect_length(parts, 2L)
  names(parts) <- c("modern", "legacy")
  as_description <- function(label, specification) {
    clauses <- strsplit(specification, ",", fixed = TRUE)[[1L]]
    clauses <- sub("^([<>=!~]+)[[:space:]]*", "\\1 ", trimws(clauses))
    paste0(label, " (", paste(clauses, collapse = ", "), ")")
  }
  requirement <- function(requirements, package) {
    line <- grep(paste0("^", package, "(\\[[^]]*\\])?[<>=!~]"), requirements, value = TRUE)
    expect_length(line, 1L)
    sub(paste0("^", package, "(\\[[^]]*\\])?"), "", line)
  }
  for (profile in names(parts)) {
    requirements <- .flair_python_requirements(profile = profile)
    expected <- c(
      as_description("Python", .flair_python_profile(profile)$python_version),
      as_description("PyTorch", requirement(requirements, "torch")),
      as_description("Transformers", requirement(requirements, "transformers"))
    )
    if (profile == "modern") {
      expected <- c(expected, as_description("Flair", requirement(requirements, "flair")))
    }
    for (text in expected) {
      expect_match(parts[[profile]], text, fixed = TRUE, info = profile)
    }
  }
  # The legacy profile ships the same Flair release as the modern one.
  expect_identical(requirement(.flair_python_requirements(profile = "legacy"), "flair"),
                   requirement(.flair_python_requirements(profile = "modern"), "flair"))
})
