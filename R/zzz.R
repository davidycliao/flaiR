#' @section Session settings:
#' Loading flaiR declares its Python requirements with
#' [reticulate::py_require()], unless Python is already running; in that case
#' a startup message explains how to proceed. Loading also sets these
#' environment variables, but only when they are unset, and restores them when
#' the package is unloaded:
#' * `KMP_DUPLICATE_LIB_OK=TRUE` on all platforms, so PyTorch can start when
#'   another OpenMP runtime is already loaded. Set it to `FALSE` before loading
#'   flaiR to opt out.
#' * `OMP_NUM_THREADS=1` and `MKL_NUM_THREADS=1` on macOS. Set your own values
#'   before loading flaiR to let PyTorch use more CPU threads.
#' * `PYTORCH_ENABLE_MPS_FALLBACK=1`, `GRPC_PYTHON_BUILD_SYSTEM_OPENSSL=1` and
#'   `GRPC_PYTHON_BUILD_SYSTEM_ZLIB=1` on Apple Silicon.
#' * `PYTHONNOUSERSITE=1` inside Docker.
#'
#' The option `reticulate.prompt` is set to `FALSE` only when it is unset.
#' @keywords internal
"_PACKAGE"

#' @import reticulate
NULL

# Package Environment Setup ----------------------------------------------------
.pkgenv <- new.env(parent = emptyenv())

# Utilities --------------------------------------------------------------------

### Check Docker  --------------------------------------------------------------
#' @title Check Docker
#'
#' @noRd
is_docker <- function() {
  if (file.exists("/.dockerenv")) {
    return(TRUE)
  }

  if (Sys.info()["sysname"] == "Linux") {
    tryCatch({
      if (file.exists("/proc/1/cgroup")) {
        cgroup_content <- readLines("/proc/1/cgroup", n = 1)
        return(grepl("docker", cgroup_content))
      }
    }, error = function(e) {
      return(FALSE)
    })
  }

  return(FALSE)
}

### Compare Version Numbers ----------------------------------------------------
#' @title Compare Version Numbers
#'
#' @noRd
check_python_version <- function(version) {
  if (!is.character(version) || length(version) != 1L || is.na(version) ||
      !grepl("^[0-9]+\\.[0-9]+(\\.[0-9]+)?$", version)) {
    return(FALSE)
  }

  # The widest range of any profile in .flair_python_profiles
  # (R/python_dependencies.R), which is the single Python policy table.
  profile_versions <- function(field) {
    package_version(vapply(.flair_python_profiles, function(profile) {
      profile[[field]]
    }, character(1)))
  }
  min_v <- as.character(min(profile_versions("python_min")))
  max_v <- as.character(max(profile_versions("python_max")))

  parse_version <- function(v) {
    ver_parts <- strsplit(v, "\\.")[[1]]
    if (length(ver_parts) < 2) return(c(0, 0))
    c(as.numeric(ver_parts[1]), as.numeric(ver_parts[2]))
  }

  tryCatch({
    ver <- parse_version(version)
    min_ver <- parse_version(min_v)
    max_ver <- parse_version(max_v)

    if (is.na(ver[1]) || is.na(ver[2])) return(FALSE)
    if (ver[1] < min_ver[1] || ver[1] > max_ver[1]) return(FALSE)
    if (ver[1] == min_ver[1] && ver[2] < min_ver[2]) return(FALSE)
    if (ver[1] == max_ver[1] && ver[2] > max_ver[2]) return(FALSE)

    return(TRUE)
  }, error = function(e) {
    return(FALSE)
  })
}

### Session Defaults -----------------------------------------------------------

# Process-wide settings are applied at load only when the user has not chosen a
# value. Each change is recorded so that .onUnload can undo exactly what flaiR
# set, and leaves any value the user changed afterwards alone.
.flair_set_default_envvar <- function(name, value) {
  if (nzchar(Sys.getenv(name))) return(invisible(FALSE))
  previous <- Sys.getenv(name, unset = NA_character_)
  do.call(Sys.setenv, structure(list(value), names = name))
  .pkgenv$session_defaults$envvars[[name]] <- list(value = value,
                                                   previous = previous)
  invisible(TRUE)
}

.flair_set_default_option <- function(name, value) {
  if (!is.null(getOption(name))) return(invisible(FALSE))
  options(structure(list(value), names = name))
  .pkgenv$session_defaults$options[[name]] <- value
  invisible(TRUE)
}

.flair_restore_session_defaults <- function() {
  for (name in names(.pkgenv$session_defaults$envvars)) {
    setting <- .pkgenv$session_defaults$envvars[[name]]
    if (!identical(Sys.getenv(name, unset = NA_character_), setting$value)) next
    if (is.na(setting$previous)) {
      Sys.unsetenv(name)
    } else {
      do.call(Sys.setenv, structure(list(setting$previous), names = name))
    }
  }
  for (name in names(.pkgenv$session_defaults$options)) {
    if (identical(getOption(name), .pkgenv$session_defaults$options[[name]])) {
      options(structure(list(NULL), names = name))
    }
  }
  .pkgenv$session_defaults <- list(envvars = list(), options = list())
  invisible(NULL)
}

.flair_startup_note <- function(...) {
  .pkgenv$startup_notes <- c(.pkgenv$startup_notes, paste0(...))
  invisible(NULL)
}

# Package Initialization ----------------------------------------------------

#' @noRd
.onLoad <- function(libname, pkgname) {
  .pkgenv$initialized <- FALSE
  .pkgenv$startup_notes <- character()
  .pkgenv$requirements_declared <- FALSE
  if (is.null(.pkgenv$session_defaults)) {
    .pkgenv$session_defaults <- list(envvars = list(), options = list())
  }

  # A misspelled profile setting must not stop the package from loading
  # (R CMD INSTALL test-loads the namespace). install_flair() and
  # check_flairenv() still report the invalid setting when they are called.
  profile <- tryCatch(.flair_python_profile(), error = function(e) {
    fallback <- .flair_python_profile("auto")
    .flair_startup_note(
      "flaiR: ", conditionMessage(e), " Using \"auto\" (the ", fallback$name,
      " profile on this platform) for this session. Correct the setting ",
      "before calling install_flair() or check_flairenv()."
    )
    fallback
  })

  # py_require() shapes reticulate's managed environment. Before Python starts
  # it records the requirements; once reticulate's managed (ephemeral)
  # environment is running, it adds them to that environment. Any other
  # running Python ignores the declaration, so explain the situation instead.
  python_running <- reticulate::py_available(initialize = FALSE)
  managed_running <- python_running && isTRUE(tryCatch(
    reticulate::py_config()$ephemeral, error = function(e) FALSE
  ))
  if (python_running && !managed_running) {
    .flair_startup_note(
      "flaiR: Python was initialized before flaiR was loaded, so flaiR did not ",
      "declare its Python requirements. Restart R and load flaiR before other ",
      "code starts Python, or install flaiR's requirements into the running ",
      "environment; check_flairenv() lists what is missing."
    )
  } else {
    # With the managed environment running, py_require() warns (rather than
    # errors) when it cannot add the requirements, e.g. on a Python version
    # outside the profile's range.
    warned <- FALSE
    withCallingHandlers(
      reticulate::py_require(.flair_python_requirements(profile = profile$name),
                             python_version = profile$python_version),
      warning = function(w) warned <<- TRUE
    )
    .pkgenv$requirements_declared <- !warned
  }

  # Lets PyTorch start when another OpenMP runtime is already loaded in the
  # process (an abort otherwise, common on macOS and with conda builds on
  # Windows). Set KMP_DUPLICATE_LIB_OK=FALSE before loading flaiR to opt out.
  .flair_set_default_envvar("KMP_DUPLICATE_LIB_OK", "TRUE")

  if (Sys.info()["sysname"] == "Darwin" && Sys.info()["machine"] == "arm64") {
    .flair_set_default_envvar("PYTORCH_ENABLE_MPS_FALLBACK", "1")
    .flair_set_default_envvar("GRPC_PYTHON_BUILD_SYSTEM_OPENSSL", "1")
    .flair_set_default_envvar("GRPC_PYTHON_BUILD_SYSTEM_ZLIB", "1")
  }

  # Single-threaded OpenMP/MKL on macOS unless the user chose a thread count.
  # PyTorch reads these when it is first imported.
  if (Sys.info()["sysname"] == "Darwin") {
    .flair_set_default_envvar("OMP_NUM_THREADS", "1")
    .flair_set_default_envvar("MKL_NUM_THREADS", "1")
  }

  if (is_docker()) {
    .flair_set_default_envvar("PYTHONNOUSERSITE", "1")
  }

  .flair_set_default_option("reticulate.prompt", FALSE)
}

#' @noRd
.onUnload <- function(libpath) {
  .flair_restore_session_defaults()
}

#' @noRd
.onAttach <- function(libname, pkgname) {
  selection <- tryCatch(.flair_startup_selection_message(), error = function(e) {
    paste0("flaiR: Python dependencies are declared through reticulate. ",
           "Use check_flairenv() to see which Python is used and why.")
  })
  for (note in c(.pkgenv$startup_notes, selection)) packageStartupMessage(note)
}
