#' Check the selected Flair Python environment
#'
#' Inspect the Python environment selected by reticulate and verify the shared
#' dependency requirements. This explicit check initializes Python if necessary;
#' the default managed environment may download dependencies on first use.
#' User-selected virtualenv and Conda environments are inspected as selected.
#'
#' @return A list with `status`, `message`, `path`, `python_version`,
#'   `flair_version`, `is_docker` and, when available, `versions` and
#'   `unmet_requirements`. A failed check returns `status = FALSE` with details.
#' @examples
#' \dontrun{
#' check_flairenv()
#' }
#' @export
check_flairenv <- function() {
  result <- list(
    status = FALSE,
    message = "Python environment has not been checked",
    path = NULL,
    python_version = NULL,
    flair_version = NULL,
    is_docker = is_docker()
  )

  tryCatch({
    config <- reticulate::py_config()
    result$path <- config$python
    result$python_version <- as.character(config$version)
    if (!check_python_version(result$python_version)) {
      result$message <- "Unsupported Python version; use Python 3.9 through 3.12."
      return(result)
    }

    metadata <- reticulate::import("importlib.metadata")
    requirements <- reticulate::import("packaging.requirements")
    # Explicit installers may select a supported 0.15.x release instead of the
    # default pinned release; validate it with the same override policy.
    selected_flair <- tryCatch(metadata$version("flair"), error = function(e) NULL)
    result["flair_version"] <- list(selected_flair)
    specifications <- .flair_python_requirements(selected_flair)
    versions <- list()
    unmet <- character()
    for (specification in specifications) {
      requirement <- requirements$Requirement(specification)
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
      result$message <- paste("Unmet Python requirements:", paste(unmet, collapse = "; "))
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
    result$message <- paste("Environment check failed:", conditionMessage(e))
    result
  })
}
