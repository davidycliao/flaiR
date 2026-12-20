# Flair keeps its cache in FLAIR_CACHE_ROOT, or in ".flair" under Python's
# home directory (flair/__init__.py). On Windows, R's "~" is usually the
# Documents folder while Python's home is USERPROFILE.
.flair_cache_dir <- function() {
  cache_root <- Sys.getenv("FLAIR_CACHE_ROOT", unset = "")
  if (nzchar(cache_root)) {
    return(path.expand(cache_root))
  }
  home <- path.expand("~")
  if (.Platform$OS.type == "windows") {
    profile <- Sys.getenv("USERPROFILE", unset = "")
    if (nzchar(profile)) home <- profile
  }
  file.path(home, ".flair")
}

#' @title Clear Flair Cache
#'
#' @description
#' This function deletes the cache directory of the Flair Python library,
#' including all downloaded models, embeddings and datasets.
#'
#' @details The cache directory is the one Flair itself uses: the
#' `FLAIR_CACHE_ROOT` environment variable when it is set, and otherwise
#' `.flair` in the user's home directory (`~/.flair`; on Windows, `.flair`
#' in the folder given by `USERPROFILE`). Use [show_flair_cache()] to list
#' its contents first.
#'
#' The default `.flair` folder is deleted as a whole. A folder named by
#' `FLAIR_CACHE_ROOT` can also hold files that are not Flair's, so there only
#' the `models`, `embeddings` and `datasets` folders that Flair creates are
#' deleted, and the folder itself and its other files are kept. The function
#' stops without deleting anything when the cache directory is a root folder,
#' or is or contains a home folder or the current working directory.
#' @param ... The argument passed to next.
#' @return Returns NULL invisibly. Messages are printed indicating whether
#' the cache was found and cleared.
#' @export
#'
#' @examples
#' \dontrun{
#' clear_flair_cache()
#' }
clear_flair_cache <- function(...) {
  # flair cache directory
  flair_cache_dir <- .flair_cache_dir()

  # Check if the directory still exists
  if (!dir.exists(flair_cache_dir)) {
    cat("Flair cache directory does not exist.\n")
    return(invisible(NULL))
  }

  # FLAIR_CACHE_ROOT may point anywhere; never delete a root folder or a
  # folder that is or contains a home folder or the working directory.
  normalize <- function(path) {
    path <- normalizePath(path, winslash = "/", mustWork = FALSE)
    if (.Platform$OS.type == "windows") tolower(path) else path
  }
  protected <- c(path.expand("~"), Sys.getenv(c("HOME", "USERPROFILE")),
                 getwd())
  protected <- normalize(protected[nzchar(protected)])
  target <- normalize(flair_cache_dir)
  contains <- protected == target |
    startsWith(protected, paste0(sub("/+$", "", target), "/"))
  if (dirname(target) == target || any(contains)) {
    stop("The Flair cache directory '", flair_cache_dir, "' is a root ",
         "folder, or is or contains a home folder or the working directory; ",
         "it will not be deleted. Check FLAIR_CACHE_ROOT.", call. = FALSE)
  }

  # A FLAIR_CACHE_ROOT folder can hold other files too, so only the folders
  # Flair creates there are deleted; the default .flair folder is Flair's own.
  if (nzchar(Sys.getenv("FLAIR_CACHE_ROOT", unset = ""))) {
    cache_files <- c("models", "embeddings", "datasets")
    cache_files <- cache_files[dir.exists(file.path(flair_cache_dir, cache_files))]
    targets <- file.path(flair_cache_dir, cache_files)
  } else {
    cache_files <- list.files(flair_cache_dir)
    targets <- flair_cache_dir
  }

  # List files in the flair cache directory
  if(length(cache_files) > 0) {
    cat("Files in flair cache directory:\n")
    print(cache_files)
  } else {
    cat("No files in flair cache directory.\n")
  }

  # Remove the directory (or Flair's folders in FLAIR_CACHE_ROOT) and contents
  unlink(targets, recursive = TRUE)
  cat("Flair cache directory has been cleared.\n")

  return(invisible(NULL))
}


#' @title  Show Flair Cache Preloaed flair's Directory
#'
#' @description This function lists the contents of the flair cache directory
#' and returns them as a data frame. It does not change or delete anything;
#' use [clear_flair_cache()] to delete the cache.
#'
#' @details The cache directory is the one Flair itself uses: the
#' `FLAIR_CACHE_ROOT` environment variable when it is set, and otherwise
#' `.flair` in the user's home directory (`~/.flair`; on Windows, `.flair`
#' in the folder given by `USERPROFILE`).
#'
#' @return A data frame containing the file paths of the contents in the flair
#' cache directory. If the directory does not exist or is empty, NULL is returned.
#' @export
#' @examples
#' \dontrun{
#' show_flair_cache()
#' }
show_flair_cache <- function() {
  flair_cache_dir <- .flair_cache_dir()

  # Check if the directory still exists
  if (!dir.exists(flair_cache_dir)) {
    cat("Flair cache directory does not exist.\n")
    return(NULL)
  }

  # List all files and directories in the flair cache directory
  cache_contents <- list.files(flair_cache_dir, full.names = TRUE, recursive = TRUE)

  if (length(cache_contents) > 0) {
    cat("Contents in flair cache directory:\n")

    # Create a data frame with the cache contents
    cache_df <- data.frame(FilePath = cache_contents, stringsAsFactors = FALSE)
    print(cache_df)

    return(cache_df)
  } else {
    cat("No contents in flair cache directory.\n")
    return(NULL)
  }
}

#' @title Check the Device for Accelerating PyTorch
#'
#' @description This function verifies if the specified device is available for
#' PyTorch and returns the name of the device to use. A device that is not
#' available falls back to the CPU with a warning.
#'
#' @details
#' Accepted values are `"cpu"`, `"cuda"`, `"cuda:<index>"` (for example
#' `"cuda:0"` or `"cuda:1"`) and `"mps"` (or `"mps:0"`). CUDA devices are
#' checked with `torch.cuda.is_available()` and `torch.cuda.device_count()`.
#' MPS (Apple silicon) is checked with `torch.backends.mps.is_available()`,
#' which is `TRUE` only on Apple silicon Macs with macOS 12.3 or later and a
#' PyTorch build with MPS support. More information at:
#' <https://developer.apple.com/metal/pytorch/>.
#'
#' @param device A character string specifying the device type.
#' @param verbose Logical. If `TRUE`, a message names the device that is used.
#'
#' @return A character string with the device to use, such as `"cpu"`,
#' `"cuda:0"` or `"mps"`.
#'
#' @importFrom reticulate import
#' @keywords internal
check_device <- function(device, verbose = TRUE) {
  if (!is.character(device) || length(device) != 1L || is.na(device) ||
      !nzchar(trimws(device))) {
    stop("device must be a single character string such as \"cpu\", ",
         "\"cuda:0\" or \"mps\".", call. = FALSE)
  }
  device <- tolower(trimws(device))

  if (device == "cpu") {
    if (verbose) message("CPU is used.")
    return("cpu")
  }

  pytorch <- reticulate::import("torch")

  if (grepl("^cuda(:[0-9]+)?$", device)) {
    if (!isTRUE(pytorch$cuda$is_available())) {
      warning("CUDA is not available on this machine. Using CPU.", call. = FALSE)
      return("cpu")
    }
    index <- if (grepl(":", device, fixed = TRUE)) {
      as.integer(sub("^cuda:", "", device))
    } else {
      0L
    }
    device_count <- as.integer(pytorch$cuda$device_count())
    if (index >= device_count) {
      warning(sprintf("CUDA device '%s' does not exist (%d CUDA device(s) found). Using CPU.",
                      device, device_count), call. = FALSE)
      return("cpu")
    }
    if (verbose) message("CUDA is available and will be used: ", device)
    return(device)
  }

  if (grepl("^mps(:0)?$", device)) {
    if (!isTRUE(pytorch$backends$mps$is_available())) {
      warning("MPS is not available. It needs a Mac with Apple silicon, ",
              "macOS 12.3 or later and a PyTorch build with MPS support. ",
              "Using CPU.", call. = FALSE)
      return("cpu")
    }
    if (verbose) message("MPS is used on Apple silicon.")
    return("mps")
  }

  warning("Unknown device specified: '", device, "'. Falling back to use CPU.",
          call. = FALSE)
  "cpu"
}

# The device of a PyTorch module, read from its last parameter, or NULL if
# unknown. Not the first: Flair keeps WordEmbeddings matrices on the CPU
# (force_cpu) whatever device the rest of the model is on.
.module_device <- function(module) {
  tryCatch({
    parameters <- reticulate::iterate(module$parameters())
    if (!length(parameters)) NULL else parameters[[length(parameters)]]$device
  }, error = function(e) NULL)
}

# Move a Flair model to `device` for the duration of a call. Flair builds its
# input tensors on the global flair.device, so the model and flair.device must
# be changed together. With device = NULL the model stays where it is and
# flair.device follows it. Returns a function that restores both; call it
# with on.exit(). Objects that are not Python modules (e.g. test doubles) are
# left alone.
.use_flair_device <- function(tagger, device = NULL) {
  if (!inherits(tagger, "python.builtin.object")) {
    return(function() invisible(NULL))
  }
  flair <- reticulate::import("flair")
  old_flair_device <- flair$device
  old_tagger_device <- .module_device(tagger)
  if (is.null(device)) {
    if (!is.null(old_tagger_device)) {
      reticulate::py_set_attr(flair, "device", old_tagger_device)
    }
    return(function() {
      reticulate::py_set_attr(flair, "device", old_flair_device)
      invisible(NULL)
    })
  }
  torch <- reticulate::import("torch")
  restore <- function() {
    if (!is.null(old_tagger_device)) {
      try(tagger$to(old_tagger_device), silent = TRUE)
    }
    reticulate::py_set_attr(flair, "device", old_flair_device)
    invisible(NULL)
  }
  move <- function(name) {
    target <- torch$device(name)
    reticulate::py_set_attr(flair, "device", target)
    invisible(tagger$to(target))
  }
  tryCatch(move(device), error = function(e) {
    warning(sprintf("Could not use device '%s': %s\nUsing CPU instead.",
                    device, conditionMessage(e)), call. = FALSE)
    tryCatch(move("cpu"), error = function(e2) {
      restore()
      stop(e2)
    })
  })
  restore
}

# The annotation layer a Flair model writes its predictions to.
.tagger_label_type <- function(tagger, default) {
  for (field in c("label_type", "tag_type")) {
    value <- tryCatch(tagger[[field]], error = function(e) NULL)
    if (is.character(value) && length(value) == 1L && !is.na(value) &&
        nzchar(value)) {
      return(value)
    }
  }
  default
}

#' @title Check the Specified Batch Size
#'
#' @description Validates if the given batch size is a positive integer.
#'
#' @param batch_size Integer. The batch size to be checked.
#' @keywords internal
check_batch_size <- function(batch_size) {
  if (!is.numeric(batch_size) || length(batch_size) != 1L ||
      is.na(batch_size) || !is.finite(batch_size) ||
      batch_size <= 0 || (batch_size %% 1 != 0)) {
    stop("Invalid batch size. It must be a positive integer.")
  }
}


#' @title Check the texts and document IDs
#'
#' @description Validates if the given texts and document IDs are not NULL or empty.
#'
#' @param texts List. A list of texts.
#' @param doc_ids List. A list of document IDs.
#' @keywords internal
check_texts_and_ids <- function(texts, doc_ids) {
  if (is.null(texts) || length(texts) == 0) {
    stop("The texts cannot be NULL or empty.")
  }

  if (is.null(doc_ids)) {
    warning("doc_ids is NULL. Auto-assigning doc_ids.")
    doc_ids <- seq_along(texts)
  } else if (length(texts) != length(doc_ids)) {
    stop("The lengths of texts and doc_ids do not match.")
  }
  list(texts = texts, doc_ids = doc_ids)
}


#' @title Check the `show.text_id` Parameter
#'
#' @description Validates if the given `show.text_id` is a logical value.
#'
#' @param show.text_id Logical. The parameter to be checked.
#' @keywords internal
check_show.text_id <- function(show.text_id) {
  if (!is.logical(show.text_id) || is.na(show.text_id)) {
    stop("show.text_id should be a non-NA logical value.")
  }
}


#' @title  Perform Garbage Collection Based on Condition
#'
#' @description This function checks the value of `gc.active` to determine whether
#' or not to perform garbage collection. If `gc.active` is `TRUE`,
#' the function will perform garbage collection and then send a
#' message indicating the completion of this process.
#'
#' @param gc.active A logical value indicating whether or not to
#'     activate garbage collection.
#' @param msg The message to show after garbage collection, or `NULL` for
#'     no message.
#'
#' @return A message indicating that garbage collection was performed
#' if `gc.active` was `TRUE`. Otherwise, no action is taken or message is
#' displayed.
#'
#' @keywords internal
check_and_gc <- function(gc.active,
                         msg = "Garbage collection after processing all texts") {
  if (!is.logical(gc.active) || length(gc.active) != 1L || is.na(gc.active)) {
    stop("gc.active should be a logical value.")
  }

  if (isTRUE(gc.active)) {
    gc()
    if (!is.null(msg)) message(msg)
  }
}


#' @title Check the Given Language Models against Supported Languages Models
#'
#' @description This function checks whether a provided language is supported.
#' If it's not, it stops the execution and returns a message indicating the
#' supported languages.
#'
#' @param language The language to check.
#' @param supported_lan_models A vector of supported languages.
#'
#' @return This function does not return anything, but stops execution if the
#' check fails.
#'
#' @examples
#' # Assuming 'en' is a supported language and 'abc' is not:
#' check_language_supported("en", c("en", "de", "fr"))
#' # check_language_supported("abc", c("en", "de", "fr")) # will stop execution
#' @export
#' @keywords internal
check_language_supported <- function(language, supported_lan_models) {
  attempt::stop_if_all(
    !language %in% supported_lan_models,
    isTRUE,
    msg = paste0("Unsupported language. Supported languages are: ",
                 paste(supported_lan_models, collapse = ", "),
                 ".")
  )
}


#' @title Check Environment Pre-requisites
#'
#' @description This function checks if Python is installed, if the flair module
#' is available in Python,
#'
#' using the Python environment selected by reticulate.
#' @param ... passing additional arguments.
#' @return A message detailing any missing pre-requisites.
#' @keywords internal
check_prerequisites <- function(...) {
  if (!reticulate::py_module_available("flair")) {
    stop(
      "Cannot import Flair in the selected Python environment. ",
      "Run check_flairenv() for details. To prepare a separate environment, ",
      "run install_flair(), restart R, and select it with ",
      "reticulate::use_virtualenv('r-flair', required = TRUE).",
      call. = FALSE
    )
  }
  invisible(TRUE)
}


#' @title Retrieve Flair Version
#'
#' @description Gets the version of the installed Flair module in the current
#' Python environment.
#'
#' @keywords internal
#' @return Character string representing the version of Flair. If Flair is not
#' installed, this may return `NULL` or cause an error.
get_flair_version <- function(...) {
  flair <- reticulate::import("flair")
  # Assuming flair has an attribute `__version__` (this might not be true)
  return(flair$`__version__`)
}


#' @title Check Flair
#'
#' @description
#' Determines if the Flair Python module is available in the current Python
#' environment.
#'
#' @keywords internal
#' @return Logical. `TRUE` if Flair is installed, otherwise `FALSE`.
check_flair_installed <- function(...) {
  return(reticulate::py_module_available("flair"))
}


#' @title Check for Available Python Installation
#'
#' @description
#' This function checks whether reticulate can initialize its selected Python.
#'
#' @param ... any param to run.
#' @return Logical. `TRUE` if Python is installed, `FALSE` otherwise.
#' @keywords internal
check_python_installed <- function(...) {
  reticulate::py_available(initialize = TRUE)
}


# The interpreter pip should act on. An explicit python_path wins. Otherwise
# use the Python this R session has already started (the one flaiR uses);
# never start or provision Python just to find out which one that would be.
.resolve_python_path <- function(python_path, caller) {
  if (!is.null(python_path)) {
    return(python_path)
  }
  if (!reticulate::py_available(initialize = FALSE)) {
    stop("Python has not been started in this R session, so it is not known ",
         "which interpreter flaiR uses. Either use flaiR (or run ",
         "reticulate::py_config()) first and then call ", caller, " again, ",
         "or pass python_path explicitly, for example ",
         "python_path = \"~/.virtualenvs/r-flair/bin/python\".", call. = FALSE)
  }
  if (isTRUE(reticulate::py_config()$ephemeral)) {
    stop("This R session uses reticulate's managed Python environment ",
         "(reticulate::py_require()), which should not be changed with pip. ",
         "Declare the package with reticulate::py_require() at the start of a ",
         "new R session instead, or pass python_path to use another interpreter.",
         call. = FALSE)
  }
  reticulate::py_exe()
}

# Warn when python_path is not the interpreter of this R session. `target` is
# the output of printing sys.executable and sys.prefix in python_path. With a
# running Python, environments are compared by sys.prefix, so two virtual
# environments built on the same base Python are told apart. Otherwise the
# folder of RETICULATE_PYTHON, if set, is compared with that of sys.executable
# (comparing folders avoids resolving a virtual environment's symlinked
# python to its base interpreter).
.check_session_python <- function(python_path, target) {
  if (length(target) < 2L) {
    return(invisible(NULL))
  }
  target_executable <- target[[length(target) - 1L]]
  target_prefix <- target[[length(target)]]
  same_path <- function(x, y) {
    identical(normalizePath(x, winslash = "/", mustWork = FALSE),
              normalizePath(y, winslash = "/", mustWork = FALSE))
  }
  if (reticulate::py_available(initialize = FALSE)) {
    session_prefix <- tryCatch(reticulate::import("sys")$prefix,
                               error = function(e) NULL)
    if (!is.character(session_prefix) || length(session_prefix) != 1L) {
      return(invisible(NULL))
    }
    same <- same_path(target_prefix, session_prefix)
  } else {
    r_py <- Sys.getenv("RETICULATE_PYTHON", unset = "")
    if (!nzchar(r_py)) {
      return(invisible(NULL))
    }
    same <- same_path(dirname(target_executable), dirname(path.expand(r_py)))
  }
  if (!same) {
    warning("Python location is not the same as the current R session: ",
            python_path, " is not the interpreter flaiR uses, so flaiR will ",
            "not see this change.", call. = FALSE)
  }
  invisible(NULL)
}

#' @title Install a Specific Python Package and Return Its Version
#'
#' @description This function installs a Python package with pip into the
#' Python interpreter that this R session (and therefore flaiR) uses, or into
#' the interpreter given by `python_path`, and returns the installed version.
#'
#' @details When `python_path` is `NULL`, the interpreter is the one
#' reticulate has already started in this session (`reticulate::py_exe()`).
#' If Python has not been started yet, the function stops and asks for
#' `python_path`; it does not start Python itself. If the session uses
#' reticulate's managed environment (`reticulate::py_require()`), the function
#' stops, because that environment should be changed with
#' `reticulate::py_require()` instead. If `python_path` names a different
#' interpreter from the one flaiR uses, a warning says so: flaiR will not see
#' packages installed there.
#'
#' pip itself is upgraded only when `upgrade_pip = TRUE`.
#'
#' @param package_name The name of the Python package to install.
#' @param package_version The version of the Python package to install. If `NULL`,
#'  the latest version is installed.
#' @param python_path The path to the Python interpreter to be used for
#' installation. If `NULL` (the default), the interpreter this R session uses
#' (see Details).
#' @param upgrade_pip Logical. If `TRUE`, run `pip install --upgrade pip`
#' before installing the package. Default is `FALSE`.
#' @return A list containing the package name, installed version, and the path
#' to the Python interpreter used for installation.
#'
#' @examples
#' \dontrun{
#' # Install into the Python interpreter this R session already uses
#' install_python_package(package_name = "flair", package_version = "0.15.1")
#'
#' # Install into a specific interpreter
#' install_python_package("flair", "0.15.1",
#'                        python_path = "~/.virtualenvs/r-flair/bin/python")
#' }
#' @export
install_python_package <- function(package_name, package_version = NULL,
                                   python_path = NULL, upgrade_pip = FALSE) {
  if (!is.character(package_name) || length(package_name) != 1L ||
      is.na(package_name) ||
      !grepl("^[A-Za-z0-9]([A-Za-z0-9._-]*[A-Za-z0-9])?$", package_name)) {
    stop("package_name must be a valid Python distribution name.", call. = FALSE)
  }
  if (!is.null(package_version) &&
      (length(package_version) != 1L || is.na(package_version) ||
       !(is.character(package_version) || is.numeric(package_version)) ||
       !nzchar(as.character(package_version)))) {
    stop("package_version must be NULL or a single version.", call. = FALSE)
  }
  if (!is.logical(upgrade_pip) || length(upgrade_pip) != 1L || is.na(upgrade_pip)) {
    stop("upgrade_pip must be TRUE or FALSE.", call. = FALSE)
  }
  python_path <- .resolve_python_path(python_path, "install_python_package()")
  package_ref <- if (is.null(package_version)) package_name else
    paste0(package_name, "==", package_version)
  if (is.null(package_version)) {
    warning("No version was specified; installing the current version of ",
            package_name, ".", call. = FALSE)
  }

  sys_py <- .python_package_command(
    python_path, c("-c", "import sys; print(sys.executable); print(sys.prefix)"),
    "Failed to inspect the selected Python interpreter"
  )
  message("Using Python at: ", python_path)
  .check_session_python(python_path, sys_py)

  if (upgrade_pip) {
    .python_package_command(
      python_path, c("-m", "pip", "install", "--upgrade", "pip"),
      "Failed to update pip in the selected Python environment"
    )
  }
  .python_package_command(
    python_path, c("-m", "pip", "install", package_ref),
    paste0("Failed to install Python package '", package_name, "'")
  )
  package_version_installed <- .python_package_command(
    python_path,
    c("-c", "import importlib.metadata as metadata; import sys; print(metadata.version(sys.argv[1]))",
      package_name),
    paste0("Failed to retrieve the installed version of '", package_name, "'")
  )
  if (!length(package_version_installed)) {
    stop("Failed to retrieve the installed package version.", call. = FALSE)
  }
  package_version_installed <- package_version_installed[[length(package_version_installed)]]
  message("Package '", package_name, "' installed successfully, version: ", package_version_installed)
  list(package_name = package_name, package_version = package_version_installed,
       python_path = python_path)
}

# Use argument boundaries for paths, requirement strings and Python snippets.
# A failed subprocess is an error even if its output happens to look valid.
.python_package_command <- function(python_path, args, action, runner = base::system2) {
  if (!is.character(python_path) || length(python_path) != 1L ||
      is.na(python_path) || !nzchar(python_path)) {
    stop("python_path must identify a Python interpreter.", call. = FALSE)
  }
  output <- tryCatch(
    suppressWarnings(runner(path.expand(python_path), args = shQuote(args),
                            stdout = TRUE, stderr = TRUE)),
    error = function(e) stop(action, ": ", conditionMessage(e), call. = FALSE)
  )
  status <- attr(output, "status", exact = TRUE)
  if (!is.null(status) && status != 0L) {
    stop(action, " (exit status ", status, ")",
         if (length(output)) paste0(":\n", paste(output, collapse = "\n")) else "",
         call. = FALSE)
  }
  output
}

#' @title Uninstall a Python Package
#'
#' @description `uninstall_python_package` function uninstalls a specified Python
#' package with pip from the Python interpreter that this R session (and
#' therefore flaiR) uses, or from the interpreter given by `python_path`.
#' Finally, `uninstall_python_package` verifies that the package has been
#' successfully uninstalled.
#'
#' @details The interpreter is chosen as in [install_python_package()]: when
#' `python_path` is `NULL`, the one reticulate has already started in this
#' session; if Python has not been started, the function stops and asks for
#' `python_path`.
#'
#' Before anything is removed, an interactive session asks for confirmation.
#' A non-interactive session stops with an error unless `confirm = TRUE`.
#'
#' @param package_name The name of the Python package to uninstall.
#' @param python_path The path to the Python executable. If `NULL` (the
#' default), the interpreter this R session uses (see Details).
#' @param confirm Logical. If `TRUE`, uninstall without asking. Default is
#' `FALSE`.
#'
#' @return Invisibly returns TRUE if the package is successfully uninstalled
#' and FALSE if the user declines; otherwise it stops with an error message.
#' @export
#'
#' @examples
#' \dontrun{
#' uninstall_python_package("numpy")
#'
#' # In scripts, confirm explicitly
#' uninstall_python_package("numpy", confirm = TRUE)
#' }
uninstall_python_package <- function(package_name, python_path = NULL,
                                     confirm = FALSE) {
  if (!is.character(package_name) || length(package_name) != 1L ||
      is.na(package_name) ||
      !grepl("^[A-Za-z0-9]([A-Za-z0-9._-]*[A-Za-z0-9])?$", package_name)) {
    stop("package_name must be a valid Python distribution name.", call. = FALSE)
  }
  if (!is.logical(confirm) || length(confirm) != 1L || is.na(confirm)) {
    stop("confirm must be TRUE or FALSE.", call. = FALSE)
  }
  python_path <- .resolve_python_path(python_path, "uninstall_python_package()")
  if (!confirm) {
    if (!interactive()) {
      stop("uninstall_python_package() would remove '", package_name, "' from ",
           python_path, ". Pass confirm = TRUE to uninstall in a ",
           "non-interactive session.", call. = FALSE)
    }
    answer <- utils::askYesNo(
      sprintf("Uninstall the Python package '%s' from %s?", package_name,
              python_path),
      default = FALSE
    )
    if (!isTRUE(answer)) {
      message("Uninstall cancelled.")
      return(invisible(FALSE))
    }
  }
  .python_package_command(
    python_path, c("-m", "pip", "uninstall", "-y", package_name),
    paste0("Failed to uninstall Python package '", package_name, "'")
  )
  # Distribution names (e.g. scikit-learn) need not be valid import names.
  check_code <- paste(
    "import importlib.metadata as metadata", "import sys", "try:",
    "    metadata.distribution(sys.argv[1])", "except metadata.PackageNotFoundError:",
    "    sys.exit(0)", "print('Package is still installed', file=sys.stderr)",
    "sys.exit(1)", sep = "\n"
  )
  .python_package_command(
    python_path, c("-c", check_code, package_name),
    paste0("Failed to verify removal of Python package '", package_name, "'")
  )
  message("Package '", package_name, "' was successfully uninstalled.")
  invisible(TRUE)
}
