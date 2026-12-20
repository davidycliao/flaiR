# install_python_package() and uninstall_python_package() never run a real
# subprocess here: .python_package_command() is mocked.

# By default these tests behave as if Python had not been started and
# RETICULATE_PYTHON were unset, whatever the test process looks like.
local_package_session <- function(python_running = FALSE, reticulate_python = NA,
                                  .env = parent.frame()) {
  local_flair_envvars(RETICULATE_PYTHON = reticulate_python, .env = .env)
  local_mocked_bindings(py_available = function(initialize = FALSE) python_running,
                        .package = "reticulate", .env = .env)
}

# Records every command; the interpreter inspection prints sys.executable and
# sys.prefix, the version query prints a version.
local_package_commands <- function(executable = NULL, prefix = "/test/prefix",
                                   version = "1.2.3", .env = parent.frame()) {
  calls <- new.env(parent = emptyenv())
  calls$list <- list()
  local_mocked_bindings(
    .python_package_command = function(python_path, args, action, ...) {
      calls$list[[length(calls$list) + 1L]] <- list(python = python_path, args = args)
      if (identical(args[[1L]], "-c")) {
        if (grepl("sys.executable", args[[2L]], fixed = TRUE)) {
          return(c(if (is.null(executable)) python_path else executable, prefix))
        }
        if (grepl("metadata.version", args[[2L]], fixed = TRUE)) return(version)
      }
      character()
    }, .package = "flaiR", .env = .env
  )
  calls
}

test_that("Python package installation uses the explicitly selected interpreter", {
  local_package_session()
  calls <- local_package_commands()
  python <- file.path(tempdir(), "selected python", "bin", "python")
  result <- suppressMessages(install_python_package("scikit-learn", "1.2.3",
                                                    python_path = python))
  expect_identical(result$python_path, python)
  expect_identical(result$package_version, "1.2.3")
  expect_length(calls$list, 3L)
  expect_true(all(vapply(calls$list, function(call) identical(call$python, python), logical(1))))
  expect_match(calls$list[[1L]]$args[[2L]], "sys.prefix", fixed = TRUE)
  expect_identical(calls$list[[2L]]$args, c("-m", "pip", "install", "scikit-learn==1.2.3"))
  expect_identical(tail(calls$list[[3L]]$args, 1L), "scikit-learn")
})

test_that("pip is upgraded only when upgrade_pip = TRUE", {
  local_package_session()
  calls <- local_package_commands()
  suppressMessages(install_python_package("example", "1.2.3", "/test/python"))
  upgrades <- vapply(calls$list, function(call) "--upgrade" %in% call$args, logical(1))
  expect_false(any(upgrades))

  calls <- local_package_commands()
  suppressMessages(install_python_package("example", "1.2.3", "/test/python",
                                          upgrade_pip = TRUE))
  expect_identical(calls$list[[2L]]$args, c("-m", "pip", "install", "--upgrade", "pip"))
  expect_identical(calls$list[[3L]]$args, c("-m", "pip", "install", "example==1.2.3"))
  for (invalid in list(NA, "yes", c(TRUE, FALSE))) {
    expect_error(install_python_package("example", "1.2.3", "/test/python",
                                        upgrade_pip = invalid),
                 "upgrade_pip must be TRUE or FALSE", fixed = TRUE)
  }
})

test_that("a failed pip install cannot report an existing version as success", {
  local_package_session()
  version_queried <- FALSE
  local_mocked_bindings(
    .python_package_command = function(python_path, args, action, ...) {
      if (identical(args[[1L]], "-c")) {
        if (grepl("sys.executable", args[[2L]], fixed = TRUE)) {
          return(c(python_path, "/test/prefix"))
        }
        version_queried <<- TRUE
        return("old-version")
      }
      if ("example==1.2.3" %in% args) stop("pip rejected requested version")
      character()
    }, .package = "flaiR"
  )
  expect_error(
    suppressMessages(install_python_package("example", "1.2.3", python_path = "/test/python")),
    "pip rejected requested version", fixed = TRUE
  )
  expect_false(version_queried)
})

test_that("without python_path, nothing runs until Python has been started", {
  local_package_session(python_running = FALSE)
  calls <- local_package_commands()
  expect_error(install_python_package("example", "1.2.3"),
               "Python has not been started", fixed = TRUE)
  expect_error(uninstall_python_package("example", confirm = TRUE),
               "Python has not been started", fixed = TRUE)
  expect_length(calls$list, 0L)
})

test_that("without python_path, the running interpreter is used, never the managed one", {
  local_package_session(python_running = TRUE)
  ephemeral <- TRUE
  local_mocked_bindings(
    py_config = function(...) list(python = "/session/bin/python", ephemeral = ephemeral),
    py_exe = function() "/session/bin/python",
    import = function(module, ...) {
      expect_identical(module, "sys")
      list(prefix = "/session")
    },
    .package = "reticulate"
  )
  calls <- local_package_commands(prefix = "/session")
  expect_error(install_python_package("example", "1.2.3"),
               "reticulate's managed Python environment", fixed = TRUE)
  expect_error(uninstall_python_package("example", confirm = TRUE),
               "reticulate's managed Python environment", fixed = TRUE)
  expect_length(calls$list, 0L)

  ephemeral <- FALSE
  expect_no_warning(result <- suppressMessages(install_python_package("example", "1.2.3")))
  expect_identical(result$python_path, "/session/bin/python")
  expect_true(all(vapply(calls$list, function(call) {
    identical(call$python, "/session/bin/python")
  }, logical(1))))
})

test_that("a python_path other than the session's interpreter gives a warning", {
  # Python running: environments are compared by sys.prefix.
  local_package_session(python_running = TRUE)
  local_mocked_bindings(import = function(...) list(prefix = "/session"),
                        .package = "reticulate")
  local_package_commands(prefix = "/other-env")
  expect_warning(suppressMessages(install_python_package("example", "1.2.3", "/other-env/bin/python")),
                 "not the same as the current R session", fixed = TRUE)
  local_package_commands(prefix = "/session")
  expect_no_warning(suppressMessages(install_python_package("example", "1.2.3", "/session/bin/python")))

  # Python not running: the folder of RETICULATE_PYTHON is compared.
  local_package_session(python_running = FALSE, reticulate_python = "/a/bin/python")
  local_package_commands(executable = "/b/bin/python", prefix = "/b")
  expect_warning(suppressMessages(install_python_package("example", "1.2.3", "/b/bin/python")),
                 "not the same as the current R session", fixed = TRUE)
  local_package_commands(executable = "/a/bin/python3", prefix = "/a")
  expect_no_warning(suppressMessages(install_python_package("example", "1.2.3", "/a/bin/python3")))

  # Without RETICULATE_PYTHON there is nothing to compare with.
  local_package_session(python_running = FALSE, reticulate_python = NA)
  local_package_commands(executable = "/b/bin/python", prefix = "/b")
  expect_no_warning(suppressMessages(install_python_package("example", "1.2.3", "/b/bin/python")))
})

test_that("package versions are validated and a missing version is announced", {
  local_package_session()
  calls <- local_package_commands()
  for (invalid in list(NA_character_, c("1", "2"), "", TRUE)) {
    expect_error(install_python_package("example", invalid, "/test/python"),
                 "package_version must be NULL or a single version", fixed = TRUE)
  }
  expect_length(calls$list, 0L)
  expect_warning(suppressMessages(install_python_package("example", NULL, "/test/python")),
                 "No version was specified", fixed = TRUE)
  expect_identical(calls$list[[2L]]$args, c("-m", "pip", "install", "example"))
})

test_that("uninstall succeeds only after pip and distribution absence checks pass", {
  local_package_session()
  calls <- local_package_commands()
  result <- suppressMessages(uninstall_python_package("scikit-learn", "/selected python",
                                                      confirm = TRUE))
  expect_true(result)
  expect_length(calls$list, 2L)
  expect_true(all(vapply(calls$list, function(call) identical(call$python, "/selected python"), logical(1))))
  expect_identical(calls$list[[1L]]$args, c("-m", "pip", "uninstall", "-y", "scikit-learn"))
  expect_identical(tail(calls$list[[2L]]$args, 1L), "scikit-learn")
})

test_that("a non-interactive uninstall needs confirm = TRUE before anything runs", {
  skip_if(interactive(), "interactive sessions ask for confirmation instead")
  local_package_session()
  calls <- local_package_commands()
  expect_error(uninstall_python_package("example", "/test/python"),
               "Pass confirm = TRUE", fixed = TRUE)
  for (invalid in list(NA, "yes", c(TRUE, TRUE))) {
    expect_error(uninstall_python_package("example", "/test/python", confirm = invalid),
                 "confirm must be TRUE or FALSE", fixed = TRUE)
  }
  expect_length(calls$list, 0L)
})

test_that("uninstall reports pip failures and packages that remain installed", {
  local_package_session()
  for (phase in c("pip", "verification")) {
    local_mocked_bindings(
      .python_package_command = function(python_path, args, action, ...) {
        if ((phase == "pip" && identical(args[[1L]], "-m")) ||
            (phase == "verification" && identical(args[[1L]], "-c"))) {
          stop(action, " (exit status 1)")
        }
        character()
      }, .package = "flaiR"
    )
    expect_error(uninstall_python_package("example", "/test/python", confirm = TRUE),
                 "exit status 1", fixed = TRUE)
  }
})

test_that("Python command execution preserves argument boundaries and checks exit status", {
  python <- file.path(tempdir(), "python with spaces", "python")
  arguments <- c("-c", "import sys; print(sys.argv[1])", "literal; value with spaces")
  seen <- NULL
  result <- .python_package_command(python, arguments, "test action", runner = function(command, args, stdout, stderr) {
    seen <<- list(command = command, args = args, stdout = stdout, stderr = stderr)
    "literal; value with spaces"
  })
  expect_identical(seen$command, python)
  expect_identical(seen$args, shQuote(arguments))
  expect_true(seen$stdout)
  expect_true(seen$stderr)
  expect_identical(result, "literal; value with spaces")
  expect_error(
    .python_package_command(python, "-V", "test action", runner = function(...) structure("failure", status = 7L)),
    "test action (exit status 7)", fixed = TRUE
  )
  expect_error(.python_package_command(NA_character_, "-V", "test action"),
               "python_path must identify a Python interpreter", fixed = TRUE)
})

test_that("pip flags and invalid distribution names fail before any subprocess", {
  local_package_session()
  calls <- local_package_commands()
  invalid <- list("--requirement=/tmp/requirements.txt", "--user", "a; echo injected",
                  "name[extra]", "name ", "-leading", "trailing-", "a/b", "", ".",
                  NA_character_, character(), c("one", "two"))
  for (name in invalid) {
    expect_error(install_python_package(name, "1.2.3", "/test/python"),
                 "valid Python distribution name", fixed = TRUE)
    expect_error(uninstall_python_package(name, "/test/python", confirm = TRUE),
                 "valid Python distribution name", fixed = TRUE)
  }
  expect_length(calls$list, 0L)
})

test_that("valid distribution names with hyphens dots and underscores are accepted", {
  local_package_session()
  local_package_commands()
  for (name in c("scikit-learn", "google.auth", "a_b", "A1-B2", "a", "0")) {
    expect_no_error(suppressMessages(install_python_package(name, "1.2.3", "/test/python")))
    expect_true(suppressMessages(uninstall_python_package(name, "/test/python", confirm = TRUE)))
  }
})
