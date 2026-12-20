#' @title Import a Flair Python Module
#'
#' @description Internal helper used by the flaiR wrappers to import a Flair
#' module (for example `"flair.data"`) through reticulate. On success it returns
#' exactly what `reticulate::import()` returns.
#'
#' When the import fails because the module, Flair, or one of its dependencies
#' is missing (a Python `ImportError`, including `ModuleNotFoundError`), or
#' because reticulate cannot start Python at all, it stops with an error of
#' class `flaiR_import_error` that explains how to inspect and repair the
#' environment. The original error text is kept at the end of the message and
#' the original condition is stored in its `parent` field. Any other error is
#' re-raised unchanged.
#'
#' @param module Name of the Python module to import, e.g. `"flair.models"`.
#'
#' @return The imported Python module.
#'
#' @importFrom reticulate import
#' @keywords internal
#' @noRd
.flair_import <- function(module) {
  tryCatch(
    import(module),
    error = function(e) {
      original <- conditionMessage(e)
      if (inherits(e, "python.builtin.ImportError") ||
          grepl("ModuleNotFoundError|ImportError|No module named", original)) {
        reason <- paste0("Flair or one of its dependencies is not available ",
                         "in the Python environment that reticulate is using.")
      } else if (!inherits(e, "python.builtin.BaseException") &&
                 grepl("python", original, ignore.case = TRUE)) {
        reason <- "reticulate could not start Python."
      } else {
        stop(e)
      }
      stop(errorCondition(
        paste0(
          "Cannot import the Python module '", module, "': ", reason, "\n",
          "  * Run check_flairenv() to see which Python is selected and ",
          "what is missing.\n",
          "  * To prepare a separate environment, run install_flair(), ",
          "restart R, and select it with ",
          "reticulate::use_virtualenv(\"r-flair\", required = TRUE) ",
          "before using flaiR.\n",
          "Original error: ", original
        ),
        class = "flaiR_import_error",
        parent = e,
        call = NULL
      ))
    }
  )
}
