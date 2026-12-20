# Shared Python policy. Package requirements are shipped in inst/python so that
# GitHub installs, explicit installers and Docker use the same resolver input.
.flair_python_profiles <- list(
  modern = list(python_min = "3.11", python_max = "3.12",
                requirements_file = "requirements.txt",
                macos_min = "14", macos_kernel_min = 23L),
  legacy = list(python_min = "3.9", python_max = "3.12",
                requirements_file = "requirements-legacy.txt")
)

.flair_is_macos_intel <- function(os = Sys.info()[["sysname"]],
                                 arch = R.version$arch) {
  identical(os, "Darwin") && is.character(arch) && length(arch) == 1L &&
    !is.na(arch) && grepl("x86|i[3-6]86|amd64", arch, ignore.case = TRUE)
}

.flair_macos_older_than_modern <- function(os = Sys.info()[["sysname"]],
                                         release = Sys.info()[["release"]]) {
  if (!identical(os, "Darwin") || !is.character(release) ||
      length(release) != 1L || is.na(release)) return(FALSE)
  kernel_major <- suppressWarnings(as.integer(
    strsplit(release, ".", fixed = TRUE)[[1L]][1L]
  ))
  !is.na(kernel_major) && kernel_major < .flair_python_profiles$modern$macos_kernel_min
}

.flair_python_profile <- function(profile = NULL) {
  source <- NULL
  if (is.null(profile)) {
    profile <- getOption("flaiR.python_profile")
    source <- "option flaiR.python_profile"
  }
  if (is.null(profile)) {
    profile <- Sys.getenv("FLAIR_PYTHON_PROFILE", "auto")
    if (identical(profile, "")) profile <- "auto"
    source <- "environment variable FLAIR_PYTHON_PROFILE"
  }
  if (!is.character(profile) || length(profile) != 1L || is.na(profile) ||
      !profile %in% c("auto", names(.flair_python_profiles))) {
    # Name the setting when the value did not come from an explicit argument.
    origin <- if (!is.null(source)) {
      paste0(" (", source, " is ", paste(deparse(profile), collapse = " "), ")")
    } else ""
    stop("profile must be one of 'auto', 'modern', or 'legacy'", origin, ".",
         call. = FALSE)
  }
  requested <- profile
  if (profile == "auto") {
    profile <- if (.flair_is_macos_intel() || .flair_macos_older_than_modern()) {
      "legacy"
    } else "modern"
  }
  config <- .flair_python_profiles[[profile]]
  upper <- as.integer(strsplit(config$python_max, ".", fixed = TRUE)[[1L]])
  upper[[2L]] <- upper[[2L]] + 1L
  upper <- paste(upper, collapse = ".")
  c(list(name = profile, requested = requested), config,
    list(python_upper = upper,
         python_version = paste0(">=", config$python_min, ",<", upper)))
}

.flair_profile_platform_error <- function(profile) {
  if (profile$name == "modern" && .flair_is_macos_intel()) {
    return(paste0(
      "The modern profile is unavailable for macOS Intel or x86 R: ",
      "PyTorch >= 2.13 has no official macOS x86_64 wheels. ",
      "Use profile = \"legacy\", or use native Apple Silicon R and Python."
    ))
  }
  if (profile$name == "modern" && .flair_macos_older_than_modern()) {
    return(paste0(
      "The modern profile requires macOS ", profile$macos_min, " or newer for ",
      "the official PyTorch wheels. Use profile = \"legacy\" on this older ",
      "macOS installation, or update macOS."
    ))
  }
  NULL
}

.flair_profile_supports_python <- function(version, profile) {
  check_python_version(version) &&
    package_version(version) >= package_version(profile$python_min) &&
    package_version(version) < package_version(profile$python_upper)
}

.flair_profile_python_error <- function(version, profile) {
  detail <- paste0(
    "Unsupported Python version for the ", profile$name, " profile; use Python ",
    profile$python_min, " through ", profile$python_max, ". Installed/requested: ",
    paste(version, collapse = ", "), "."
  )
  if (profile$name == "modern" && check_python_version(version)) {
    detail <- paste0(detail,
      " To keep Python 3.9 or 3.10, choose profile = \"legacy\"; ",
      "otherwise use a Python 3.11 or 3.12 interpreter.")
  }
  detail
}

.flair_python_requirements <- function(flair_version = NULL, profile = NULL) {
  config <- .flair_python_profile(profile)
  path <- system.file("python", config$requirements_file, package = "flaiR",
                      mustWork = TRUE)
  requirements <- trimws(readLines(path, warn = FALSE))
  requirements <- requirements[nzchar(requirements) &
                                 !startsWith(requirements, "#")]

  if (!is.null(flair_version)) {
    if (!is.character(flair_version) || length(flair_version) != 1L ||
        is.na(flair_version) ||
        !grepl("^0\\.15\\.[0-9]+$", flair_version) ||
        package_version(flair_version) < package_version("0.15.1")) {
      stop("flair_version must be a supported release (>= 0.15.1, < 0.16).",
           call. = FALSE)
    }
    requirements[startsWith(requirements, "flair[")] <-
      paste0("flair[word-embeddings]==", flair_version)
  }

  requirements
}
