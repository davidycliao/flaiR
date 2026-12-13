with_flair_profile_settings <- function(code, option = NULL,
                                        environment = NA_character_) {
  previous_option <- options("flaiR.python_profile")
  previous_environment <- Sys.getenv("FLAIR_PYTHON_PROFILE", unset = NA_character_)
  on.exit({
    options(previous_option)
    if (is.na(previous_environment)) Sys.unsetenv("FLAIR_PYTHON_PROFILE") else
      Sys.setenv(FLAIR_PYTHON_PROFILE = previous_environment)
  }, add = TRUE)
  options(flaiR.python_profile = option)
  if (is.na(environment)) Sys.unsetenv("FLAIR_PYTHON_PROFILE") else
    Sys.setenv(FLAIR_PYTHON_PROFILE = environment)
  force(code)
}

test_that("profile selection respects explicit arguments, options and environment", {
  local_mocked_bindings(.flair_is_macos_intel = function() FALSE,
                        .flair_macos_older_than_modern = function() FALSE,
                        .package = "flaiR")
  expect_identical(with_flair_profile_settings(
    .flair_python_profile()$name, option = "modern", environment = "legacy"
  ), "modern")
  expect_identical(with_flair_profile_settings(
    .flair_python_profile("legacy")$name, option = "modern", environment = "modern"
  ), "legacy")
  expect_identical(with_flair_profile_settings(
    .flair_python_profile()$name, environment = "legacy"
  ), "legacy")
  expect_identical(with_flair_profile_settings(.flair_python_profile()$name), "modern")
  expect_identical(with_flair_profile_settings(
    .flair_python_profile()$name, environment = ""
  ), "modern")
  for (invalid in list("", "unknown", NA_character_, c("modern", "legacy"), TRUE)) {
    expect_error(.flair_python_profile(invalid), "profile must be one of")
  }
})

test_that("auto uses legacy for macOS x86 R", {
  expect_true(.flair_is_macos_intel("Darwin", "x86_64"))
  expect_true(.flair_is_macos_intel("Darwin", "i386"))
  expect_false(.flair_is_macos_intel("Darwin", "arm64"))
  expect_false(.flair_is_macos_intel("Darwin", "aarch64"))
  expect_false(.flair_is_macos_intel("Linux", "x86_64"))
  expect_false(.flair_is_macos_intel("Windows", "x86_64"))
  local_mocked_bindings(.flair_is_macos_intel = function() TRUE, .package = "flaiR")
  expect_identical(.flair_python_profile("auto")$name, "legacy")
  expect_identical(.flair_python_profile("modern")$name, "modern")
})

test_that("modern and legacy manifests retain their distinct supported ranges", {
  modern <- .flair_python_requirements(profile = "modern")
  legacy <- .flair_python_requirements(profile = "legacy")
  expect_true(all(c("flair[word-embeddings]==0.15.1", "torch>=2.13,<2.14",
                    "transformers[sentencepiece]>=4.51.3,<4.52",
                    "scikit-learn>=1.8.0") %in% modern))
  expect_true(all(c("flair[word-embeddings]==0.15.1", "torch>=2.2.2,<2.6",
                    "transformers[sentencepiece]>=4.37.2,<4.50",
                    "scikit-learn>=1.6.1,<1.7; python_version < \"3.10\"") %in% legacy))
  common <- c("ftfy>=6.3.1", "tqdm>=4.67.3", "conllu>=4.0,<7.0.0",
              "gensim>=4.4,<5", "sentencepiece==0.2.1")
  expect_true(all(common %in% modern))
  expect_true(all(common %in% legacy))
  expect_true("numpy>=1.26.4,<3" %in% modern)
  expect_true("numpy>=1.26.4,<2" %in% legacy)
  expect_identical(.flair_python_profile("modern")$python_version, ">=3.11,<3.13")
  expect_identical(.flair_python_profile("legacy")$python_version, ">=3.9,<3.13")
})

test_that("profile-specific installation preserves positional arguments and selection", {
  calls <- list()
  local_mocked_bindings(.flair_is_macos_intel = function() FALSE,
                        .flair_macos_older_than_modern = function() FALSE,
                        .package = "flaiR")
  local_mocked_bindings(
    py_install = function(...) {
      call <- list(...)
      call$requirements_content <- readLines(call$requirements, warn = FALSE)
      calls[[length(calls) + 1L]] <<- call
    },
    py_config = function(...) stop("Installation must not initialize Python"),
    import = function(...) stop("Installation must not import Python"),
    use_python = function(...) stop("Installation must not switch Python"),
    use_virtualenv = function(...) stop("Installation must not switch Python"),
    .package = "reticulate"
  )
  with_flair_profile_settings(
    suppressMessages(install_flair(FALSE, NULL, NULL, "legacy-env", "3.9")),
    option = "legacy"
  )
  suppressMessages(install_flair(envname = "modern-env", profile = "modern"))
  expect_identical(calls[[1L]]$envname, "legacy-env")
  expect_identical(calls[[1L]]$python_version, "3.9")
  expect_identical(calls[[1L]]$requirements_content, .flair_python_requirements(profile = "legacy"))
  expect_identical(calls[[2L]]$requirements_content, .flair_python_requirements(profile = "modern"))
  expect_error(install_flair(python_version = "3.10", profile = "modern"),
               'choose profile = "legacy"', fixed = TRUE)
  expect_error(install_flair(python_version = "3.13", profile = "legacy"),
               "Unsupported Python version", fixed = TRUE)
  for (invalid in list(NA_character_, 3.11, c("3.11", "3.12"))) {
    expect_error(install_flair(python_version = invalid),
                 "python_version must be a single non-NA version string", fixed = TRUE)
  }
  expect_length(calls, 2L)
})

test_that("modern on macOS Intel is rejected before installation or Python discovery", {
  local_mocked_bindings(.flair_is_macos_intel = function() TRUE, .package = "flaiR")
  local_mocked_bindings(
    py_install = function(...) stop("Installer must not be called"),
    py_config = function(...) stop("Python discovery must not be called"),
    import = function(...) stop("Python must not initialize"),
    .package = "reticulate"
  )
  expect_error(install_flair(profile = "modern"), 'Use profile = "legacy"', fixed = TRUE)
  result <- check_flairenv(profile = "modern")
  expect_false(result$status)
  expect_identical(result$profile, "modern")
  expect_null(result$path)
  expect_match(result$message, "no official macOS x86_64 wheels", fixed = TRUE)
  expect_match(result$message, 'profile = "legacy"', fixed = TRUE)
})

test_that("modern rejects older Python while reporting the selected profile and cause", {
  local_mocked_bindings(.flair_is_macos_intel = function() FALSE,
                        .flair_macos_older_than_modern = function() FALSE,
                        .package = "flaiR")
  local_mocked_bindings(
    py_config = function(...) list(python = "/selected/python", version = "3.10.13"),
    import = function(...) stop("Version rejection must happen before import"),
    use_python = function(...) stop("Diagnostics must not switch Python"),
    .package = "reticulate"
  )
  result <- check_flairenv(profile = "modern")
  expect_false(result$status)
  expect_identical(result$profile, "modern")
  expect_identical(result$python_requirement, ">=3.11,<3.13")
  expect_identical(result$path, "/selected/python")
  expect_identical(result$python_version, "3.10.13")
  expect_match(result$message, "Unsupported Python version", fixed = TRUE)
  expect_match(result$message, 'choose profile = "legacy"', fixed = TRUE)
})

test_that("older macOS falls back to legacy and explains explicit modern rejection", {
  expect_true(.flair_macos_older_than_modern("Darwin", "22.6.0"))
  expect_false(.flair_macos_older_than_modern("Darwin", "23.0.0"))
  expect_false(.flair_macos_older_than_modern("Darwin", "25.1.0"))
  expect_false(.flair_macos_older_than_modern("Linux", "6.8.0"))
  expect_false(.flair_macos_older_than_modern("Darwin", NA_character_))
  local_mocked_bindings(.flair_is_macos_intel = function() FALSE,
                        .flair_macos_older_than_modern = function() TRUE,
                        .package = "flaiR")
  local_mocked_bindings(
    py_install = function(...) stop("Installer must not be called"),
    py_config = function(...) stop("Python discovery must not be called"),
    .package = "reticulate"
  )
  expect_identical(.flair_python_profile("auto")$name, "legacy")
  expect_error(install_flair(profile = "modern"), "requires macOS 14", fixed = TRUE)
  result <- check_flairenv(profile = "modern")
  expect_false(result$status)
  expect_identical(result$profile, "modern")
  expect_match(result$message, 'Use profile = "legacy"', fixed = TRUE)
})

test_that("each profile declares its own requirements without changing Python selection", {
  variables <- c("RETICULATE_PYTHON", "RETICULATE_PYTHON_ENV", "KMP_DUPLICATE_LIB_OK",
                 "PYTORCH_ENABLE_MPS_FALLBACK", "GRPC_PYTHON_BUILD_SYSTEM_OPENSSL",
                 "GRPC_PYTHON_BUILD_SYSTEM_ZLIB", "OMP_NUM_THREADS", "MKL_NUM_THREADS",
                 "PYTHONNOUSERSITE")
  previous <- Sys.getenv(variables, unset = NA_character_)
  previous_options <- options("reticulate.prompt")
  previous_initialized <- .pkgenv$initialized
  available_before <- reticulate::py_available(initialize = FALSE)
  on.exit({
    for (name in variables) {
      if (is.na(previous[[name]])) Sys.unsetenv(name) else
        do.call(Sys.setenv, setNames(list(previous[[name]]), name))
    }
    options(previous_options)
    .pkgenv$initialized <- previous_initialized
  }, add = TRUE)
  Sys.setenv(RETICULATE_PYTHON = "/explicit/python", RETICULATE_PYTHON_ENV = "chosen-env")
  declared <- NULL
  local_mocked_bindings(
    py_require = function(packages, python_version, ...) {
      declared <<- list(packages = packages, python_version = python_version)
    },
    py_config = function(...) stop("Loading must not initialize Python"),
    import = function(...) stop("Loading must not import Python"),
    use_python = function(...) stop("Loading must not switch Python"),
    use_virtualenv = function(...) stop("Loading must not switch Python"),
    .package = "reticulate"
  )
  local_mocked_bindings(is_docker = function() TRUE, .package = "flaiR")
  for (profile in c("modern", "legacy")) with_flair_profile_settings({
    .onLoad(NULL, "flaiR")
    expect_identical(declared$packages, .flair_python_requirements(profile = profile))
    expect_identical(declared$python_version, .flair_python_profile(profile)$python_version)
    expect_identical(getOption("flaiR.python_profile"), profile)
    expect_identical(Sys.getenv("FLAIR_PYTHON_PROFILE"), "auto")
    expect_identical(Sys.getenv("RETICULATE_PYTHON"), "/explicit/python")
    expect_identical(Sys.getenv("RETICULATE_PYTHON_ENV"), "chosen-env")
  }, option = profile, environment = "auto")
  expect_identical(reticulate::py_available(initialize = FALSE), available_before)
})
