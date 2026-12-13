#' @keywords internal
"_PACKAGE"

#' @import reticulate
NULL

# Package Environment Setup ----------------------------------------------------
.pkgenv <- new.env(parent = emptyenv())

### Add Version Constants ------------------------------------------------------

# Python package requirements live in inst/python/requirements.txt.
.pkgenv$package_constants <- list(
  python_min_version = "3.9",
  python_max_version = "3.12"
)

### Add Installation State Tracking --------------------------------------------

.pkgenv$installation_state <- new.env(parent = emptyenv())

### ANSI Color Codes -----------------------------------------------------------
.pkgenv$colors <- list(
  green = "\033[32m",
  red = "\033[31m",
  blue = "\033[34m",
  yellow = "\033[33m",
  reset = "\033[39m",
  bold = "\033[1m",
  reset_bold = "\033[22m"
)

### Initialize Module Storage
.pkgenv$modules <- list(
  flair = NULL,
  flair_embeddings = NULL,
  torch = NULL
)

# Utilities --------------------------------------------------------------------

### Embeddings Verification ----------------------------------------------------
#' @title Embedding Verification
#'
#' @noRd
verify_embeddings <- function(quiet = TRUE) {
  tryCatch({
    if(!quiet) log_msg("Verifying word embeddings support...", show_status = TRUE)
    gensim <- reticulate::import("gensim.models")
    if(!quiet) log_msg("Word embeddings support verified", show_status = TRUE)
    TRUE
  }, error = function(e) {
    if(!quiet) log_msg(
      sprintf("%sWarning: Word embeddings support not available%s",
              .pkgenv$colors$yellow,
              .pkgenv$colors$reset),
      is_error = TRUE
    )
    FALSE
  })
}

### Get System Information -----------------------------------------------------

#' @title Get System Information
#'
#' @noRd
get_system_info <- function() {
  os_name <- Sys.info()["sysname"]
  os_version <- switch(
    os_name,
    "Darwin" = tryCatch(
      system("sw_vers -productVersion", intern = TRUE)[1],
      error = function(e) "Unknown"
    ),
    "Windows" = tryCatch(
      system("ver", intern = TRUE)[1],
      error = function(e) "Unknown"
    ),
    tryCatch(
      system("cat /etc/os-release | grep PRETTY_NAME", intern = TRUE)[1],
      error = function(e) "Unknown"
    )
  )

  list(name = os_name, version = os_version)
}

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

  min_v <- .pkgenv$package_constants$python_min_version
  max_v <- .pkgenv$package_constants$python_max_version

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

### Message Handling  ----------------------------------------------------------

#' @title Log Message Handling
#'
#' @noRd
log_msg <- function(msg, is_error = FALSE, show_status = TRUE, quiet = FALSE) {
  should_show <- is_error ||
    (!quiet && show_status) ||
    (!quiet && grepl("error|Error|ERROR|failed|Failed|FAILED|Building wheel",
                     msg, ignore.case = TRUE))

  if (should_show) {
    packageStartupMessage(
      if (is_error) .pkgenv$colors$red else "",
      msg,
      if (is_error) .pkgenv$colors$reset else ""
    )
  }
}

#' @title Print Status Messages
#'
#' @noRd
print_status <- function(component, version = NULL, status = TRUE,
                         extra_message = NULL, quiet = FALSE) {
  if (!quiet || !status) {
    symbol <- if (status) "\u2713" else "\u2717"
    color <- if (status) .pkgenv$colors$green else .pkgenv$colors$red

    formatted_component <- sprintf("%-20s", paste0(component, ":"))

    msg <- sprintf("%s%s%s%s %s",
                   formatted_component,
                   color,
                   symbol,
                   .pkgenv$colors$reset,
                   if(!is.null(version)) version else "")

    if (component == "Python" && !is.null(version)) {
      ver_num <- as.numeric(strsplit(version, "\\.")[[1]][1:2])
      ver_major <- ver_num[1]
      ver_minor <- ver_num[2]

      if (ver_major == 3 && ver_minor < 9) {
        msg <- paste0(msg, sprintf(
          "\n%sWarning: Python 3.8 will be deprecated in future Flair NLP versions.%s",
          .pkgenv$colors$yellow,
          .pkgenv$colors$reset
        ))
      } else if (ver_major == 3 && ver_minor >= 13) {
        msg <- paste0(msg, sprintf(
          "\n%sWarning: Python 3.13+ compatibility not fully tested.%s",
          .pkgenv$colors$yellow,
          .pkgenv$colors$reset
        ))
      }
    }

    packageStartupMessage(msg)
    if (!is.null(extra_message) && (!quiet || !status)) {
      packageStartupMessage(extra_message)
    }
  }
}

# Compatibility helper for callers of the former automatic installer.
# Installation is explicit and always targets a separate environment.
install_dependencies <- function(venv = "r-flair", quiet = TRUE) {
  if (is.null(venv)) venv <- "r-flair"
  install_flair(envname = venv)
  invisible(TRUE)
}

### Initialize Required Modules ------------------------------------------------

#' @title Initialize Required Modules
#'
#' @noRd
#'
initialize_modules <- function() {
  tryCatch({
    torch <- reticulate::import("torch", delay_load = TRUE)
    transformers <- reticulate::import("transformers", delay_load = TRUE)
    flair <- reticulate::import("flair", delay_load = TRUE)

    torch_version <- reticulate::py_get_attr(torch, "__version__")
    transformers_version <- reticulate::py_get_attr(transformers, "__version__")
    flair_version <- reticulate::py_get_attr(flair, "__version__")

    cuda_info <- list(
      available = torch$cuda$is_available(),
      device_name = if (torch$cuda$is_available()) {
        tryCatch({
          props <- torch$cuda$get_device_properties(0)
          props$name
        }, error = function(e) NULL)
      } else NULL,
      version = tryCatch(torch$version$cuda, error = function(e) NULL)
    )

    mps_available <- if(Sys.info()["sysname"] == "Darwin") {
      torch$backends$mps$is_available()
    } else FALSE

    .pkgenv$modules$flair <- flair
    .pkgenv$modules$torch <- torch

    list(
      versions = list(
        torch = torch_version,
        transformers = transformers_version,
        flair = flair_version
      ),
      device = list(
        cuda = cuda_info,
        mps = mps_available
      ),
      status = TRUE
    )
  }, error = function(e) {
    list(status = FALSE, error = e$message)
  })
}

# Package Initialization ----------------------------------------------------

#' @noRd
.onLoad <- function(libname, pkgname) {
  .pkgenv$initialized <- FALSE
  reticulate::py_require(.flair_python_requirements(),
                         python_version = .flair_python_version)

  Sys.setenv(KMP_DUPLICATE_LIB_OK = "TRUE")

  if (Sys.info()["sysname"] == "Darwin" && Sys.info()["machine"] == "arm64") {
    Sys.setenv(PYTORCH_ENABLE_MPS_FALLBACK = 1)
    Sys.setenv(GRPC_PYTHON_BUILD_SYSTEM_OPENSSL = 1)
    Sys.setenv(GRPC_PYTHON_BUILD_SYSTEM_ZLIB = 1)
  }

  if (Sys.info()["sysname"] == "Darwin") {
    Sys.setenv(OMP_NUM_THREADS = 1)
    Sys.setenv(MKL_NUM_THREADS = 1)
  }

  if (is_docker()) {
    Sys.setenv(PYTHONNOUSERSITE = "1")
    docker_python <- Sys.getenv("RETICULATE_PYTHON", "/opt/venv/bin/python")
    if (file.exists(docker_python)) {
      Sys.setenv(RETICULATE_PYTHON = docker_python)
    }
  }

  options(reticulate.prompt = FALSE)
}

#' @noRd
.onAttach <- function(libname, pkgname) {
  packageStartupMessage(
    "flaiR: Python dependencies are prepared on first use. ",
    "Use check_flairenv() to inspect the selected environment."
  )
}
