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
#'   Python 3.9 through 3.12. The default is `"3.11"`. If `envname` already
#'   exists, its Python is reused: installation stops when that Python does not
#'   match an explicitly supplied `python_version`, or is outside the profile's
#'   range.
#' @param profile One of `"auto"`, `"modern"`, or `"legacy"`. `NULL` uses
#'   option `flaiR.python_profile`, then environment variable
#'   `FLAIR_PYTHON_PROFILE`, then `"auto"`. Automatic selection uses legacy
#'   for macOS Intel or x86 R, or macOS before 14, and modern otherwise.
#'
#' @return The environment name, invisibly. Installation failures raise an error.
#' @details
#' The default automatic setup uses reticulate's managed environment on first
#' Python use and does not require this function. Another environment can take
#' priority over the managed one, for example an active `VIRTUAL_ENV`, a
#' `.venv` in the working directory, an environment named `r-flair`, or
#' `~/.virtualenvs/r-reticulate`; [check_flairenv()] reports which interpreter
#' is used and why. Use this installer to maintain a separate environment
#' yourself. After installation, call
#' `reticulate::use_virtualenv("r-flair", required = TRUE)` before the first
#' Python call. Restart R first if Python has already been initialized.
#'
#' The profile is not stored in the environment. If you install with a profile
#' other than this platform's automatic choice (for example
#' `profile = "legacy"` on Apple Silicon, Linux or Windows), set
#' `FLAIR_PYTHON_PROFILE=legacy` in `~/.Renviron` (or the project's
#' `.Renviron`), or `options(flaiR.python_profile = "legacy")` before loading
#' flaiR, so that later sessions declare and check the same requirements.
#'
#' On Linux x86_64, the PyTorch wheels on the default package index are CUDA
#' builds that also download several GB of NVIDIA libraries, even on machines
#' without a GPU. For a CPU-only environment, add the PyTorch CPU index so
#' that pip prefers its `+cpu` builds:
#' `install_flair(pip_options = c("--extra-index-url", "https://download.pytorch.org/whl/cpu"))`.
#' reticulate's managed environment uses the default index too; see the
#' quickstart vignette for a CPU-only virtualenv recipe.
#'
#' @examples
#' \dontrun{
#' install_flair()
#' reticulate::use_virtualenv("r-flair", required = TRUE)
#'
#' # CPU-only PyTorch on Linux x86_64
#' install_flair(pip_options = c("--extra-index-url",
#'                               "https://download.pytorch.org/whl/cpu"))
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
  # reticulate reuses an existing environment's Python and ignores
  # python_version, so check that interpreter before installing into it.
  existing_error <- .flair_existing_env_error(
    envname, .flair_existing_env_python(envname), python_version,
    explicit = !missing(python_version), profile = config
  )
  if (!is.null(existing_error)) stop(existing_error, call. = FALSE)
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

  automatic <- tryCatch(.flair_python_profile("auto")$name,
                        error = function(e) NULL)
  profile_note <- if (identical(config$name, automatic)) {
    paste0("The ", config$name, " profile is this platform's automatic choice.")
  } else {
    paste0("The ", config$name, " profile is not this platform's automatic ",
           "choice. To keep using it in later sessions, add FLAIR_PYTHON_PROFILE=",
           config$name, " to ~/.Renviron (or the project's .Renviron), or set ",
           "options(flaiR.python_profile = \"", config$name, "\") before loading flaiR.")
  }
  message("Flair ", config$name, " dependencies installed in '", envname, "'.\n",
          "Restart R if Python is already initialized, then select this environment:\n",
          "  reticulate::use_virtualenv(", encodeString(envname, quote = '\"'),
          ", required = TRUE)\n", profile_note)
  invisible(envname)
}

# The environment reticulate::py_install(method = "virtualenv") would reuse, if
# it exists, and its Python version (NA when it cannot be determined).
.flair_existing_env_python <- function(envname) {
  python <- tryCatch(reticulate::virtualenv_python(envname),
                     error = function(e) NULL)
  if (is.null(python)) return(NULL)
  root <- dirname(dirname(python))
  if (!file.exists(root)) return(NULL)
  list(path = root, version = .flair_interpreter_version(python, root))
}

.flair_interpreter_version <- function(python, root) {
  pattern <- "[0-9]+\\.[0-9]+(\\.[0-9]+)?"
  if (file.exists(python)) {
    output <- tryCatch(suppressWarnings(system2(
      python, "--version", stdout = TRUE, stderr = TRUE
    )), error = function(e) character())
    status <- attr(output, "status")
    output <- grep("^Python [0-9]", output, value = TRUE)
    if (is.null(status) && length(output)) {
      return(regmatches(output[[1L]], regexpr(pattern, output[[1L]])))
    }
  }
  # Fall back to the version recorded by venv, virtualenv or uv.
  config <- file.path(root, "pyvenv.cfg")
  if (file.exists(config)) {
    lines <- grep("^[[:space:]]*version(_info)?[[:space:]]*=", readLines(config, warn = FALSE),
                  value = TRUE)
    if (length(lines)) {
      value <- sub("^[^=]*=[[:space:]]*", "", lines[[1L]])
      match <- regmatches(value, regexpr(pattern, value))
      if (length(match)) return(match)
    }
  }
  NA_character_
}

.flair_existing_env_error <- function(envname, existing, python_version,
                                      explicit, profile) {
  if (is.null(existing) || is.na(existing$version)) return(NULL)
  version <- existing$version
  requested <- as.integer(strsplit(python_version, ".", fixed = TRUE)[[1L]])
  installed <- as.integer(strsplit(version, ".", fixed = TRUE)[[1L]])
  matches <- length(installed) >= length(requested) &&
    all(installed[seq_along(requested)] == requested)
  supported <- .flair_profile_supports_python(version, profile)
  if (supported && (matches || !explicit)) return(NULL)
  expected <- if (explicit && !matches) {
    paste0("python_version = \"", python_version, "\" was requested")
  } else {
    paste0("the ", profile$name, " profile supports Python ", profile$python_min,
           " through ", profile$python_max)
  }
  keep <- if (!explicit && !supported && profile$name == "modern" &&
              check_python_version(version)) {
    " To keep it, use profile = \"legacy\"."
  } else ""
  paste0(
    "The environment '", envname, "' already exists at ", existing$path,
    " and uses Python ", version, ", but ", expected, ". reticulate reuses an ",
    "existing environment's Python, so python_version would not take effect. ",
    "Remove it first with reticulate::virtualenv_remove(",
    encodeString(envname, quote = '"'), "), or choose another envname.", keep
  )
}
