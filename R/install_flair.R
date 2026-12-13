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
#'   The modern profile supports Python 3.11 through 3.12; legacy supports
#'   Python 3.9 through 3.12. The default is `"3.11"`.
#' @param profile One of `"auto"`, `"modern"`, or `"legacy"`. `NULL` uses
#'   option `flaiR.python_profile`, then environment variable
#'   `FLAIR_PYTHON_PROFILE`, then `"auto"`. Automatic selection uses legacy
#'   for macOS Intel or x86 R, or macOS before 14, and modern otherwise.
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
                          python_version = "3.11", profile = NULL) {
  if (!is.logical(force) || length(force) != 1L || is.na(force)) {
    stop("force must be a single non-NA logical value.", call. = FALSE)
  }
  if (!is.character(envname) || length(envname) != 1L ||
      is.na(envname) || !nzchar(envname)) {
    stop("envname must be a non-empty environment name or path.", call. = FALSE)
  }
  if (!is.character(python_version) || length(python_version) != 1L ||
      is.na(python_version)) {
    stop("python_version must be a single non-NA version string, such as '3.11'.",
         call. = FALSE)
  }
  if (!is.null(pip_options) &&
      (!is.character(pip_options) || anyNA(pip_options))) {
    stop("pip_options must be NULL or a character vector.", call. = FALSE)
  }

  config <- .flair_python_profile(profile)
  platform_error <- .flair_profile_platform_error(config)
  if (!is.null(platform_error)) stop(platform_error, call. = FALSE)
  if (!.flair_profile_supports_python(python_version, config)) {
    stop(.flair_profile_python_error(python_version, config), call. = FALSE)
  }
  requirements <- .flair_python_requirements(flair_version, config$name)
  # A requirements file preserves PEP 508 marker quotes on reticulate versions
  # that strip quotes from the packages argument before invoking pip.
  requirements_file <- tempfile(paste0("flair-", config$name, "-"), fileext = ".txt")
  on.exit(unlink(requirements_file), add = TRUE)
  writeLines(requirements, requirements_file)
  if (force && !"--force-reinstall" %in% pip_options) {
    pip_options <- c(pip_options, "--force-reinstall")
  }

  tryCatch(
    reticulate::py_install(
      packages = NULL, requirements = requirements_file,
      envname = envname, method = "virtualenv",
      python_version = python_version, pip = TRUE, pip_options = pip_options
    ),
    error = function(e) {
      stop("Flair ", config$name, " installation failed in '", envname, "': ",
           conditionMessage(e), call. = FALSE)
    }
  )

  message("Flair ", config$name, " dependencies installed in '", envname, "'.\n",
          "Restart R if Python is already initialized, then select this environment:\n",
          "  reticulate::use_virtualenv(", encodeString(envname, quote = '\"'),
          ", required = TRUE)")
  invisible(envname)
}
