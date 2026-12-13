#' Install Flair NLP in an isolated Python environment
#'
#' Installs the package's supported Python dependencies together, so pip can
#' resolve a consistent environment. The default is a dedicated `r-flair`
#' environment. Installation does not initialize Python in the current R session.
#'
#' @param force Logical. Reinstall packages even when already installed.
#' @param flair_version Optional supported Flair release (>= 0.15.1, < 0.16).
#'   `NULL` uses the version in the shared requirements file (currently 0.15.1).
#' @param pip_options Character vector of additional pip install options.
#' @param envname Name or path of the Python environment. Default is `"r-flair"`.
#' @param python_version Python version used when creating the environment.
#'   Python 3.9 through 3.12 are supported; the default is `"3.11"`.
#'
#' @return The environment name, invisibly. Installation failures raise an error.
#' @details
#' The default automatic setup uses reticulate's managed environment on first
#' Python use and does not require this function. Use this installer to maintain
#' a separate environment yourself. After installation, call
#' `reticulate::use_virtualenv("r-flair", required = TRUE)` before the first
#' Python call. Restart R first if Python has already been initialized.
#'
#' @examples
#' \dontrun{
#' install_flair()
#' reticulate::use_virtualenv("r-flair", required = TRUE)
#' }
#' @export
install_flair <- function(force = FALSE, flair_version = NULL,
                          pip_options = NULL, envname = "r-flair",
                          python_version = "3.11") {
  if (!is.logical(force) || length(force) != 1L || is.na(force)) {
    stop("force must be a single non-NA logical value.", call. = FALSE)
  }
  if (!is.character(envname) || length(envname) != 1L ||
      is.na(envname) || !nzchar(envname)) {
    stop("envname must be a non-empty environment name or path.", call. = FALSE)
  }
  if (!is.character(python_version) || length(python_version) != 1L ||
      is.na(python_version) || !check_python_version(python_version)) {
    stop("python_version must be a supported Python version (3.9 through 3.12).",
         call. = FALSE)
  }
  if (!is.null(pip_options) &&
      (!is.character(pip_options) || anyNA(pip_options))) {
    stop("pip_options must be NULL or a character vector.", call. = FALSE)
  }

  requirements <- .flair_python_requirements(flair_version)
  if (force && !"--force-reinstall" %in% pip_options) {
    pip_options <- c(pip_options, "--force-reinstall")
  }

  tryCatch(
    reticulate::py_install(
      packages = requirements, envname = envname, method = "virtualenv",
      python_version = python_version, pip = TRUE, pip_options = pip_options
    ),
    error = function(e) {
      stop("Flair installation failed in '", envname, "': ",
           conditionMessage(e), call. = FALSE)
    }
  )

  message("Flair dependencies installed in '", envname, "'.\n",
          "Restart R if Python is already initialized, then select this environment:\n",
          "  reticulate::use_virtualenv(", encodeString(envname, quote = '\"'),
          ", required = TRUE)")
  invisible(envname)
}
