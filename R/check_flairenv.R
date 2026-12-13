#' Check the selected Flair Python environment
#'
#' Inspect the Python environment selected by reticulate and verify the shared
#' dependency requirements. This explicit check initializes Python if necessary;
#' the default managed environment may download dependencies on first use.
#' User-selected virtualenv and Conda environments are inspected as selected.
#' Only requirements whose Python markers match the selected environment are
#' validated. Failed checks retain the original cause and include repair steps;
#' they do not update an explicitly selected environment.
#'
#' @param profile One of `"auto"`, `"modern"`, or `"legacy"`. `NULL` uses
#'   option `flaiR.python_profile`, then environment variable
#'   `FLAIR_PYTHON_PROFILE`, then `"auto"`. This chooses the requirements
#'   to validate and does not switch the selected Python environment.
#' @return A list with `status`, `message`, `path`, `python_version`,
#'   `flair_version`, `is_docker`, effective `profile`, `python_requirement`,
#'   and, when available, `versions` and
#'   `unmet_requirements`. A failed check returns `status = FALSE` with details.
#' @examples
#' \dontrun{
#' check_flairenv()
#' }
#' @export
check_flairenv <- function(profile = NULL) {
  result <- list(
    status = FALSE,
    message = "Python environment has not been checked",
    path = NULL,
    python_version = NULL,
    flair_version = NULL,
    is_docker = is_docker(),
    profile = NULL,
    python_requirement = NULL
  )

  tryCatch({
    selected_profile <- .flair_python_profile(profile)
    result$profile <- selected_profile$name
    result$python_requirement <- selected_profile$python_version
    platform_error <- .flair_profile_platform_error(selected_profile)
    if (!is.null(platform_error)) {
      result$message <- .flair_environment_failure_message(platform_error,
                                                         result$profile)
      return(result)
    }
    config <- reticulate::py_config()
    result$path <- config$python
    result$python_version <- as.character(config$version)
    if (!.flair_profile_supports_python(result$python_version, selected_profile)) {
      result$message <- .flair_environment_failure_message(
        .flair_profile_python_error(result$python_version, selected_profile),
        result$profile
      )
      return(result)
    }

    metadata <- reticulate::import("importlib.metadata")
    requirements <- reticulate::import("packaging.requirements")
    # Explicit installers may select a supported 0.15.x release instead of the
    # default pinned release; validate it with the same override policy.
    selected_flair <- tryCatch(metadata$version("flair"), error = function(e) NULL)
    result["flair_version"] <- list(selected_flair)
    specifications <- tryCatch(.flair_python_requirements(selected_flair,
                                                         result$profile),
                               error = identity)
    if (inherits(specifications, "error")) {
      if (!startsWith(conditionMessage(specifications),
                      "flair_version must be a supported release")) {
        stop(specifications)
      }
      default_requirements <- .flair_python_requirements(profile = result$profile)
      expected_flair <- default_requirements[startsWith(default_requirements, "flair[")]
      result$versions <- list(flair = selected_flair)
      result$unmet_requirements <- paste0(expected_flair, " (installed: ", selected_flair, ")")
      result$message <- .flair_environment_failure_message(paste0(
        "Unsupported installed Flair version: ", selected_flair, ". ",
        "The shared dependency profile requires ", paste(expected_flair, collapse = ", "), "."
      ), result$profile)
      return(result)
    }
    versions <- list()
    unmet <- character()
    for (specification in specifications) {
      requirement <- requirements$Requirement(specification)
      if (!is.null(requirement$marker) && !isTRUE(requirement$marker$evaluate())) {
        next
      }
      name <- requirement$name
      version <- tryCatch(metadata$version(name), error = function(e) NULL)
      if (is.null(version)) {
        unmet <- c(unmet, paste0(specification, " (not installed)"))
      } else {
        versions[[name]] <- version
        if (!requirement$specifier$contains(version, prereleases = FALSE)) {
          unmet <- c(unmet, paste0(specification, " (installed: ", version, ")"))
        }
      }
    }
    result$versions <- versions
    result["flair_version"] <- list(versions$flair)
    result$unmet_requirements <- unmet
    if (length(unmet)) {
      result$message <- .flair_environment_failure_message(
        paste("Unmet Python requirements:", paste(unmet, collapse = "; ")),
        result$profile
      )
      return(result)
    }

    # Metadata alone cannot detect binary incompatibilities or failed imports.
    reticulate::import("flair")
    reticulate::import("gensim.models")
    .pkgenv$initialized <- TRUE
    result$status <- TRUE
    result$message <- "Environment check successful"
    result
  }, error = function(e) {
    result$message <- .flair_environment_failure_message(
      paste("Environment check failed:", conditionMessage(e)), result$profile
    )
    result
  })
}

# Keep the original failure visible and append instructions for that failure.
# Diagnostics never install packages or change the user's selected environment.
.flair_environment_failure_message <- function(detail, profile = NULL) {
  profile <- if (is.character(profile) && length(profile) == 1L &&
                 !is.na(profile) && profile %in% names(.flair_python_profiles)) {
    profile
  } else "auto"
  supported_python <- if (profile == "auto") {
    "Python 3.11-3.12 for modern, or Python 3.9-3.12 for legacy"
  } else {
    config <- .flair_python_profiles[[profile]]
    paste0("Python ", config$python_min, "-", config$python_max)
  }
  guidance <- character()
  if (grepl("sbgemm_", detail, fixed = TRUE)) {
    guidance <- paste0(
      "On Linux ARM64, R can load a system OpenBLAS that conflicts with the Torch wheel. ",
      "Start a fresh R or RStudio process with the selected Torch wheel's bundled ",
      "OpenBLAS preloaded. See https://davidycliao.github.io/flaiR/articles/quickstart.html",
      "#linux-arm64-and-openblas for the startup command."
    )
  } else if (grepl(paste(c("incompatible architecture", "wrong architecture", "wrong ELF class",
                   "Exec format error", "Bad CPU type", "WinError 193",
                   "not a valid Win32"), collapse = "|"), detail, ignore.case = TRUE)) {
    guidance <- paste0("R architecture: ", R.version$arch, ". Use Python and binary ",
                       "packages built for the same architecture as R.")
  } else if (grepl(paste(c("DLL load failed", "cannot open shared object file",
                          "Library not loaded", "undefined symbol", "Symbol not found",
                          "shared library", "dlopen"), collapse = "|"),
                   detail, ignore.case = TRUE)) {
    guidance <- paste0("Check the missing library or symbol named above. Use a compatible ",
                       "Python build and binary dependencies; a system Python must provide ",
                       "the shared library required by reticulate.")
  } else if (grepl("RETICULATE_PYTHON.*does not exist|No Python installation|Python.*not found",
                   detail, ignore.case = TRUE)) {
    guidance <- "Check that RETICULATE_PYTHON names an existing, supported Python interpreter."
  }
  paste(c(
    detail, guidance,
    paste0("To prepare a separate supported environment, run ",
           "install_flair(envname = \"r-flair-clean\", python_version = \"3.11\", profile = \"",
           profile, "\") with an ",
           "available Python 3.11 interpreter, or use python_version to choose another ",
           "installed interpreter within the selected profile's range (", supported_python, ")."),
    paste0("Restart R before changing an initialized Python environment. Then select the ",
           "repaired environment with reticulate::use_virtualenv(\"r-flair-clean\", required = TRUE) ",
           "before the first Python call. If RETICULATE_PYTHON points elsewhere, update ",
           "or unset it in that fresh R session before selecting the environment.")
  ), collapse = "\n")
}
