check_environment_fixture <- function(versions = c(
  flair = "0.15.1", torch = "2.2.2", transformers = "4.49.0",
  numpy = "1.26.4", scipy = "1.12.0", gensim = "4.4.0",
  sentencepiece = "0.2.1"
), python = "3.11.9", reject = character(), fail_import = NULL) {
  imports <- character()
  initialized <- .pkgenv$initialized
  on.exit(.pkgenv$initialized <- initialized, add = TRUE)
  local_mocked_bindings(
    py_config = function(...) list(python = "/test/python", version = python),
    import = function(module, ...) {
      imports <<- c(imports, module)
      if (identical(module, fail_import)) stop("binary import failed: ", module)
      switch(module,
        "importlib.metadata" = list(version = function(name) {
          if (!name %in% names(versions)) stop("not installed")
          unname(versions[[name]])
        }),
        "packaging.requirements" = list(Requirement = function(specification) {
          name <- sub("[<>=!~\\[].*$", "", specification)
          list(name = name, specifier = list(contains = function(...) {
            !name %in% reject
          }))
        }),
        "flair" = list(), "gensim.models" = list(),
        stop("Unexpected import: ", module)
      )
    }, .package = "reticulate"
  )
  result <- check_flairenv()
  list(result = result, imports = imports)
}

test_that("environment checks preserve their result schema when Flair is missing", {
  versions <- c(torch = "2.2.2", transformers = "4.49.0", numpy = "1.26.4",
                scipy = "1.12.0", gensim = "4.4.0", sentencepiece = "0.2.1")
  check <- check_environment_fixture(versions)
  expect_false(check$result$status)
  expect_true("flair_version" %in% names(check$result))
  expect_null(check$result$flair_version)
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
