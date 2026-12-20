#' Check the selected Flair Python environment
#'
#' Inspect the Python environment selected by reticulate and verify the shared
#' dependency requirements. This explicit check initializes Python if necessary;
#' the default managed environment may download dependencies on first use.
#' Python is started the same way flaiR's NLP functions start it (for the
#' `flair` module), so the check inspects the interpreter those functions use.
#' User-selected virtualenv and Conda environments are inspected as selected.
#' Only requirements whose Python markers match the selected environment are
#' validated. Failed checks retain the original cause and include repair steps;
#' they do not update an explicitly selected environment.
#'
#' @details
#' reticulate chooses the interpreter when Python first starts in the session.
#' Its managed environment, built from the requirements flaiR declares when it
#' is loaded, is used only when nothing else takes priority. In order, these
#' take priority over it: `RETICULATE_PYTHON`; `RETICULATE_PYTHON_ENV`; an
#' environment selected with `reticulate::use_python()`, `use_virtualenv()` or
#' `use_condaenv()`; an active virtual environment (`VIRTUAL_ENV`); a Poetry or
#' Pipenv project, or a `venv`, `.venv`, `virtualenv` or `.virtualenv`
#' directory, in the working directory; an environment named `r-flair` (the
#' default of [install_flair()]); and the `r-reticulate` virtualenv. Setting
#' `RETICULATE_USE_MANAGED_VENV = "yes"` before the first Python call selects
#' the managed environment ahead of everything except `RETICULATE_PYTHON`,
#' `RETICULATE_PYTHON_ENV` and the `use_*()` functions. The returned message
#' names the selected interpreter, the reason it was selected and, on failure,
#' the matching fix.
#'
#' @param profile One of `"auto"`, `"modern"`, or `"legacy"`. `NULL` uses
#'   option `flaiR.python_profile`, then environment variable
#'   `FLAIR_PYTHON_PROFILE`, then `"auto"`. This chooses the requirements
#'   to validate and does not switch the selected Python environment.
#' @return A list with `status`, `message`, `path`, `python_version`,
#'   `flair_version`, `is_docker`, effective `profile`, `python_requirement`,
#'   `selection` (why reticulate selected this interpreter), and, when
#'   available, `versions` and `unmet_requirements`. A failed check returns
#'   `status = FALSE` with details.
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
    python_requirement = NULL,
    selection = NULL
  )
  selection <- NULL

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
    # Start Python as the NLP functions do: their import("flair.*") makes
    # reticulate look for an environment named r-flair, which py_config()
    # alone would skip. The lazy module registered here is never loaded.
    if (!reticulate::py_available(initialize = FALSE)) {
      try(reticulate::import("flair", delay_load = TRUE), silent = TRUE)
    }
    config <- reticulate::py_config()
    result$path <- config$python
    result$python_version <- as.character(config$version)
    selection <- .flair_python_selection(config)
    result$selection <- selection$reason
    if (!.flair_profile_supports_python(result$python_version, selected_profile)) {
      result$message <- .flair_environment_failure_message(
        .flair_profile_python_error(result$python_version, selected_profile),
        result$profile, selection
      )
      return(result)
    }

    metadata <- reticulate::import("importlib.metadata")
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
      ), result$profile, selection)
      return(result)
    }
    # 'packaging' is not in the standard library. Without it, installed
    # packages are still listed, so a bare environment reports what is missing.
    requirements <- tryCatch(reticulate::import("packaging.requirements"),
                             error = identity)
    packaging_error <- NULL
    if (inherits(requirements, "error")) {
      packaging_error <- requirements
      requirements <- NULL
    }
    checked <- .flair_check_requirements(specifications, metadata, requirements,
                                         result$python_version)
    versions <- checked$versions
    unmet <- checked$unmet
    if (!is.null(packaging_error)) {
      unmet <- c(paste0(
        "packaging (cannot be imported: ",
        .flair_first_line(conditionMessage(packaging_error)),
        "; transformers requires it, and installed versions cannot be ",
        "compared without it)"
      ), unmet)
    }
    result$versions <- versions
    result["flair_version"] <- list(versions$flair)
    result$unmet_requirements <- unmet
    if (length(unmet)) {
      detail <- paste("Unmet Python requirements:", paste(unmet, collapse = "; "))
      # The profile is not stored with an environment. A working legacy
      # environment checked under the automatic modern profile otherwise
      # looks broken.
      if (identical(result$profile, "modern") && !is.null(requirements)) {
        legacy <- tryCatch(.flair_check_requirements(
          .flair_python_requirements(selected_flair, "legacy"), metadata,
          requirements, result$python_version
        ), error = function(e) NULL)
        if (!is.null(legacy) && !length(legacy$unmet)) {
          detail <- paste0(
            detail, "\nThe installed packages match the legacy profile. If this ",
            "environment was installed with profile = \"legacy\", set ",
            "FLAIR_PYTHON_PROFILE=legacy (for example in ~/.Renviron) or ",
            "options(flaiR.python_profile = \"legacy\") before loading flaiR, ",
            "then run check_flairenv() again."
          )
        }
      }
      result$message <- .flair_environment_failure_message(detail,
                                                         result$profile,
                                                         selection)
      return(result)
    }

    # Metadata alone cannot detect binary incompatibilities or failed imports.
    reticulate::import("flair")
    reticulate::import("gensim.models")
    .pkgenv$initialized <- TRUE
    result$status <- TRUE
    result$message <- paste("Environment check successful.",
                            .flair_selection_line(selection))
    result
  }, error = function(e) {
    result$message <- .flair_environment_failure_message(
      paste("Environment check failed:", conditionMessage(e)), result$profile,
      selection
    )
    result
  })
}

# Validate requirement specifications against installed distributions. With
# 'packaging' unavailable (parser = NULL), only presence is checked and simple
# python_version markers are evaluated here.
.flair_check_requirements <- function(specifications, metadata, parser,
                                      python_version) {
  versions <- list()
  unmet <- character()
  for (specification in specifications) {
    requirement <- NULL
    if (is.null(parser)) {
      if (!.flair_marker_applies(specification, python_version)) next
      name <- sub("^[[:space:]]*([A-Za-z0-9][A-Za-z0-9._-]*).*$", "\\1",
                  specification)
    } else {
      requirement <- parser$Requirement(specification)
      if (!is.null(requirement$marker) && !isTRUE(requirement$marker$evaluate())) {
        next
      }
      name <- requirement$name
    }
    version <- tryCatch(metadata$version(name), error = function(e) NULL)
    if (is.null(version)) {
      unmet <- c(unmet, paste0(specification, " (not installed)"))
    } else {
      versions[[name]] <- version
      if (!is.null(requirement) &&
          !requirement$specifier$contains(version, prereleases = FALSE)) {
        unmet <- c(unmet, paste0(specification, " (installed: ", version, ")"))
      }
    }
  }
  list(versions = versions, unmet = unmet)
}

# Evaluate a `python_version <op> "x.y"` marker; other markers are kept.
.flair_marker_applies <- function(specification, python_version) {
  parts <- strsplit(specification, ";", fixed = TRUE)[[1L]]
  if (length(parts) < 2L) return(TRUE)
  marker <- trimws(paste(parts[-1L], collapse = ";"))
  match <- regmatches(marker, regexec(
    "^python_version[[:space:]]*(==|!=|<=|>=|<|>)[[:space:]]*[\"']([0-9]+(\\.[0-9]+)*)[\"']$",
    marker
  ))[[1L]]
  current <- sub("^([0-9]+\\.[0-9]+).*$", "\\1", python_version)
  if (length(match) < 3L || !grepl("^[0-9]+\\.[0-9]+$", current)) return(TRUE)
  current <- package_version(current)
  target <- package_version(match[[3L]])
  switch(match[[2L]],
    "==" = current == target, "!=" = current != target,
    "<=" = current <= target, ">=" = current >= target,
    "<" = current < target, ">" = current > target
  )
}

.flair_first_line <- function(text) {
  lines <- trimws(strsplit(text, "\n", fixed = TRUE)[[1L]])
  lines <- lines[nzchar(lines)]
  if (length(lines)) lines[[1L]] else text
}

# Keep the original failure visible and append instructions for that failure.
# Diagnostics never install packages or change the user's selected environment.
.flair_environment_failure_message <- function(detail, profile = NULL,
                                               selection = NULL) {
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
  # Say which interpreter reticulate chose and why, with the fix for that
  # reason, before the generic repair route.
  selected <- character()
  if (!is.null(selection)) {
    selected <- c(.flair_selection_line(selection), selection$fix)
    if (identical(selection$kind, "managed") &&
        isFALSE(.pkgenv$requirements_declared)) {
      selected <- c(selected, paste0(
        "Python was initialized before flaiR was loaded, so flaiR's requirements ",
        "were not added to the managed environment. Restart R and load flaiR ",
        "before other code starts Python."
      ))
    }
  }
  paste(c(
    detail, guidance, selected,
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

# Python selection -------------------------------------------------------------
# reticulate selects the interpreter when Python first starts. These helpers
# explain that choice: from py_config() once Python is running, or predicted
# from the same settings beforehand (for the startup message), without
# starting Python or running other programs.

.flair_is_virtualenv <- function(path) {
  if (!is.character(path) || length(path) != 1L || is.na(path) ||
      !nzchar(path)) {
    return(FALSE)
  }
  subdir <- if (.Platform$OS.type == "windows") "Scripts" else "bin"
  any(file.exists(file.path(path, c(file.path(subdir, "activate_this.py"),
                                    file.path(subdir, "pyvenv.cfg"),
                                    "pyvenv.cfg"))))
}

.flair_normalize_path <- function(path) {
  normalizePath(path.expand(path), winslash = "/", mustWork = FALSE)
}

# Where reticulate would find an environment called `envname`: a virtualenv,
# or a Conda environment in the usual locations (Conda itself is not run).
.flair_named_env_path <- function(envname) {
  conda_roots <- c(reticulate::miniconda_path(), "~/.conda")
  conda <- Sys.getenv("CONDA_EXE")
  if (nzchar(conda)) conda_roots <- c(conda_roots, dirname(dirname(conda)))
  # Conda records every environment it creates in ~/.conda/environments.txt.
  registered <- tryCatch(readLines("~/.conda/environments.txt", warn = FALSE),
                         error = function(e) character(), warning = function(w) character())
  registered <- trimws(registered)
  registered <- registered[basename(registered) == envname &
                             basename(dirname(registered)) == "envs"]
  candidates <- c(file.path(reticulate::virtualenv_root(), envname),
                  file.path(conda_roots, "envs", envname), registered)
  for (candidate in candidates) {
    if (dir.exists(candidate)) return(.flair_normalize_path(candidate))
  }
  NULL
}

# Mirrors reticulate's discovery order (reticulate 1.45 py_discover_config()).
# A reticulate::use_python() call cannot be seen before Python starts.
.flair_predict_python_selection <- function() {
  setting <- function(name) Sys.getenv(name, unset = NA_character_)
  managed_venv <- tolower(Sys.getenv("RETICULATE_USE_MANAGED_VENV"))
  python <- setting("RETICULATE_PYTHON")
  if (!is.na(python)) {
    if (identical(python, "managed")) return(.flair_describe_selection("managed"))
    return(.flair_describe_selection("RETICULATE_PYTHON", python))
  }
  python_env <- setting("RETICULATE_PYTHON_ENV")
  if (!is.na(python_env)) {
    return(.flair_describe_selection("RETICULATE_PYTHON_ENV", python_env))
  }
  if (managed_venv %in% c("true", "1", "yes")) {
    return(.flair_describe_selection("managed"))
  }
  virtual_env <- setting("VIRTUAL_ENV")
  if (.flair_is_virtualenv(virtual_env)) {
    return(.flair_describe_selection("VIRTUAL_ENV", virtual_env))
  }
  for (directory in c("venv", "virtualenv", ".venv", ".virtualenv")) {
    if (dir.exists(directory) && .flair_is_virtualenv(directory)) {
      return(.flair_describe_selection("project", .flair_normalize_path(directory)))
    }
  }
  named <- .flair_named_env_path("r-flair")
  if (!is.null(named)) {
    return(.flair_describe_selection("named", named, 'import("flair")'))
  }
  fallback <- setting("RETICULATE_PYTHON_FALLBACK")
  if (!is.na(fallback)) {
    return(.flair_describe_selection("RETICULATE_PYTHON_FALLBACK", fallback))
  }
  r_reticulate <- file.path(reticulate::virtualenv_root(), "r-reticulate")
  if (.flair_is_virtualenv(r_reticulate)) {
    return(.flair_describe_selection("r-reticulate",
                                     .flair_normalize_path(r_reticulate)))
  }
  if (managed_venv %in% c("false", "0", "no")) {
    return(.flair_describe_selection("fallback"))
  }
  .flair_describe_selection("managed")
}

# Explain an initialized interpreter from py_config()$forced.
.flair_python_selection <- function(config) {
  forced <- config$forced
  if (!is.character(forced) || length(forced) != 1L) forced <- NA_character_
  python <- config$python
  if (!is.character(python) || length(python) != 1L) python <- NA_character_
  kind <- if (isTRUE(config$ephemeral) || identical(forced, "py_require()")) {
    "managed"
  } else if (is.na(forced)) {
    r_reticulate <- file.path(reticulate::virtualenv_root(), "r-reticulate")
    if (!is.na(python) &&
        identical(.flair_normalize_path(dirname(dirname(python))),
                  .flair_normalize_path(r_reticulate))) {
      "r-reticulate"
    } else "fallback"
  } else if (forced %in% c("RETICULATE_PYTHON", "RETICULATE_PYTHON_ENV",
                           "VIRTUAL_ENV", "RETICULATE_PYTHON_FALLBACK")) {
    forced
  } else if (identical(forced, "use_python() function")) {
    "use_python"
  } else if (grepl("existing in the current working directory", forced,
                   fixed = TRUE)) {
    "project"
  } else if (forced %in% c("Poetry", "Pipfile")) {
    "project_tool"
  } else if (startsWith(forced, "import(")) {
    "named"
  } else if (forced %in% c("the current process", "PYTHON_SESSION_INITIALIZED")) {
    "process"
  } else if (identical(forced, "use_python(, required = FALSE)")) {
    "use_python_hint"
  } else "other"
  .flair_describe_selection(kind, python, forced)
}

.flair_describe_selection <- function(kind, path = NA_character_,
                                      forced = NA_character_) {
  managed <- paste0(
    "To use reticulate's managed environment instead, run ",
    "Sys.setenv(RETICULATE_USE_MANAGED_VENV = \"yes\") before the first Python ",
    "call (restart R first if Python is already initialized)."
  )
  not_installed <- "flaiR does not install its Python requirements here."
  module <- if (is.character(forced) && length(forced) == 1L && !is.na(forced) &&
                startsWith(forced, "import(")) {
    sub("^import\\(\"([^\".]+).*$", "\\1", forced)
  } else "flair"
  envname <- paste0("r-", module)
  info <- switch(kind,
    managed = list(
      reason = paste0("no other Python took priority, so reticulate used its ",
                      "managed environment, built from the requirements flaiR ",
                      "declares when it is loaded"),
      fix = NULL),
    RETICULATE_PYTHON = list(
      reason = "RETICULATE_PYTHON points to this interpreter",
      fix = paste(not_installed, "Install them into this interpreter, or unset",
                  "RETICULATE_PYTHON (check ~/.Renviron and the project's",
                  ".Renviron) and restart R to use reticulate's managed",
                  "environment.")),
    RETICULATE_PYTHON_ENV = list(
      reason = "RETICULATE_PYTHON_ENV names this environment",
      fix = paste(not_installed, "Install them into this environment, or unset",
                  "RETICULATE_PYTHON_ENV and restart R to use reticulate's",
                  "managed environment.")),
    use_python = list(
      reason = paste("reticulate::use_python(), use_virtualenv() or",
                     "use_condaenv() selected it"),
      fix = paste(not_installed, "In a fresh R session, select an environment",
                  "that has them, for example one created by install_flair().")),
    VIRTUAL_ENV = list(
      reason = paste("VIRTUAL_ENV names an active virtual environment, which",
                     "takes priority over reticulate's managed environment"),
      fix = paste(not_installed, "Install them into it, or in a fresh R session",
                  "run Sys.unsetenv(\"VIRTUAL_ENV\") or",
                  "Sys.setenv(RETICULATE_USE_MANAGED_VENV = \"yes\") before the",
                  "first Python call.")),
    project = list(
      reason = paste("a virtual environment in the working directory takes",
                     "priority over reticulate's managed environment"),
      fix = paste(not_installed, "Install them into it, start R in another",
                  "directory, or use the managed environment.", managed)),
    project_tool = list(
      reason = paste("the working directory is a Poetry or Pipenv project,",
                     "whose environment takes priority over reticulate's",
                     "managed environment"),
      fix = paste(not_installed, "Install them into the project environment,",
                  "start R in another directory, or use the managed",
                  "environment.", managed)),
    named = list(
      reason = paste0("an environment named '", envname, "' exists, and ",
                      "reticulate looks for it when the '", module,
                      "' module is imported"),
      fix = paste0("If it is outdated, remove it (reticulate::virtualenv_remove(\"",
                   envname, "\") or reticulate::conda_remove(\"", envname,
                   "\")) and run install_flair() again, or use the managed ",
                   "environment. ", managed)),
    `r-reticulate` = list(
      reason = paste("the r-reticulate virtualenv exists, and reticulate",
                     "prefers it to its managed environment"),
      fix = paste(not_installed, "Install them into it, select an environment",
                  "created by install_flair() with",
                  "reticulate::use_virtualenv(\"r-flair\", required = TRUE), or",
                  "use the managed environment.", managed)),
    RETICULATE_PYTHON_FALLBACK = list(
      reason = "RETICULATE_PYTHON_FALLBACK points to this interpreter",
      fix = paste(not_installed, "Install them into it, or select another",
                  "environment in a fresh R session.")),
    process = list(
      reason = "Python was already loaded in this process",
      fix = NULL),
    use_python_hint = list(
      reason = paste("a non-required reticulate::use_python() call, possibly",
                     "from another package, suggested it"),
      fix = paste(not_installed, managed)),
    fallback = list(
      reason = paste("no environment was selected or found, so reticulate used",
                     "the first suitable Python on the system"),
      fix = paste(not_installed, "Select an environment created by",
                  "install_flair(), or remove RETICULATE_USE_MANAGED_VENV=no so",
                  "that reticulate can use its managed environment.")),
    list(reason = paste0("reticulate reports: ", forced), fix = NULL)
  )
  c(list(kind = kind, path = path), info)
}

.flair_selection_line <- function(selection) {
  if (is.null(selection)) return(character())
  path <- if (is.na(selection$path)) "reticulate's managed environment" else
    selection$path
  paste0("Selected Python: ", path, ". Reason: ", selection$reason, ".")
}

# Startup message for .onAttach(). It never starts Python.
.flair_startup_selection_message <- function() {
  if (reticulate::py_available(initialize = FALSE)) {
    selection <- .flair_python_selection(reticulate::py_config())
    return(paste0("flaiR: Python is already initialized. ",
                  .flair_selection_line(selection),
                  " Use check_flairenv() to verify it."))
  }
  selection <- .flair_predict_python_selection()
  if (identical(selection$kind, "fallback")) {
    return(paste0(
      "flaiR: RETICULATE_USE_MANAGED_VENV opts out of reticulate's managed ",
      "environment, so flaiR's Python requirements are not installed ",
      "automatically. Use check_flairenv() to see which Python is used."))
  }
  target <- paste0(selection$path, " (", selection$reason, ")")
  managed <- paste0(" To use the managed environment instead, run ",
                    "Sys.setenv(RETICULATE_USE_MANAGED_VENV = \"yes\") before ",
                    "the first Python call.")
  switch(selection$kind,
    managed = paste0(
      "flaiR: Python dependencies are declared through reticulate and prepared ",
      "in its managed environment on first use, unless another Python is ",
      "selected first. Use check_flairenv() to see which Python is used and why."),
    named = paste0(
      "flaiR: reticulate is set to use ", target, ". Use check_flairenv() to ",
      "verify it.", managed),
    RETICULATE_PYTHON = ,
    RETICULATE_PYTHON_ENV = ,
    RETICULATE_PYTHON_FALLBACK = paste0(
      "flaiR: reticulate is set to use ", target, "; flaiR does not install ",
      "its Python requirements there. Use check_flairenv() to verify it."),
    paste0(
      "flaiR: reticulate is set to use ", target, ", so flaiR's Python ",
      "requirements are not installed automatically. Use check_flairenv() to ",
      "verify it.", managed)
  )
}
