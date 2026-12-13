test_that("Python package installation uses the explicitly selected interpreter", {
  calls <- list()
  python <- file.path(tempdir(), "selected python", "bin", "python")
  local_mocked_bindings(
    .python_package_command = function(python_path, args, action, ...) {
      calls[[length(calls) + 1L]] <<- list(python = python_path, args = args)
      if (identical(args[[1L]], "-c")) {
        if (grepl("sys.executable", args[[2L]], fixed = TRUE)) return(python)
        return("1.2.3")
      }
      character()
    }, .package = "flaiR"
  )
  result <- suppressWarnings(suppressMessages(install_python_package(
    "scikit-learn", "1.2.3", python_path = python
  )))
  expect_identical(result$python_path, python)
  expect_identical(result$package_version, "1.2.3")
  expect_true(all(vapply(calls, function(call) identical(call$python, python), logical(1))))
  expect_identical(calls[[3L]]$args, c("-m", "pip", "install", "scikit-learn==1.2.3"))
  expect_identical(tail(calls[[4L]]$args, 1L), "scikit-learn")
})

test_that("a failed pip install cannot report an existing version as success", {
  version_queried <- FALSE
  local_mocked_bindings(
    .python_package_command = function(python_path, args, action, ...) {
      if (identical(args[[1L]], "-c")) {
        if (grepl("sys.executable", args[[2L]], fixed = TRUE)) return(python_path)
        version_queried <<- TRUE
        return("old-version")
      }
      if ("example==1.2.3" %in% args) stop("pip rejected requested version")
      character()
    }, .package = "flaiR"
  )
  expect_error(
    suppressWarnings(suppressMessages(install_python_package("example", "1.2.3", python_path = "/test/python"))),
    "pip rejected requested version", fixed = TRUE
  )
  expect_false(version_queried)
})

test_that("uninstall succeeds only after pip and distribution absence checks pass", {
  calls <- list()
  local_mocked_bindings(
    .python_package_command = function(python_path, args, action, ...) {
      calls[[length(calls) + 1L]] <<- list(python = python_path, args = args)
      character()
    }, .package = "flaiR"
  )
  result <- suppressMessages(uninstall_python_package("scikit-learn", "/selected python"))
  expect_true(result)
  expect_length(calls, 2L)
  expect_true(all(vapply(calls, function(call) identical(call$python, "/selected python"), logical(1))))
  expect_identical(calls[[1L]]$args, c("-m", "pip", "uninstall", "-y", "scikit-learn"))
  expect_identical(tail(calls[[2L]]$args, 1L), "scikit-learn")
})

test_that("uninstall reports pip failures and packages that remain installed", {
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
    expect_error(uninstall_python_package("example", "/test/python"), "exit status 1", fixed = TRUE)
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
})

test_that("pip flags and invalid distribution names fail before any subprocess", {
  calls <- 0L
  local_mocked_bindings(
    .python_package_command = function(...) {
      calls <<- calls + 1L
      character()
    }, .package = "flaiR"
  )
  invalid <- list("--requirement=/tmp/requirements.txt", "--user", "a; echo injected",
                  "name[extra]", "name ", "-leading", "trailing-", "a/b", "", ".",
                  NA_character_, character(), c("one", "two"))
  for (name in invalid) {
    expect_error(install_python_package(name, "1.2.3", "/test/python"),
                 "valid Python distribution name", fixed = TRUE)
    expect_error(uninstall_python_package(name, "/test/python"),
                 "valid Python distribution name", fixed = TRUE)
  }
  expect_identical(calls, 0L)
})

test_that("valid distribution names with hyphens dots and underscores are accepted", {
  local_mocked_bindings(
    .python_package_command = function(python_path, args, ...) {
      if (identical(args[[1L]], "-c") && grepl("metadata.version", args[[2L]], fixed = TRUE)) {
        return("1.2.3")
      }
      character()
    }, .package = "flaiR"
  )
  for (name in c("scikit-learn", "google.auth", "a_b", "A1-B2", "a", "0")) {
    expect_no_error(suppressMessages(install_python_package(name, "1.2.3", "/test/python")))
    expect_true(suppressMessages(uninstall_python_package(name, "/test/python")))
  }
})
