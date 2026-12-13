# Shared Python policy. Package requirements are shipped in inst/python so that
# GitHub installs, explicit installers and Docker use the same resolver input.
.flair_python_version <- ">=3.9,<3.13"

.flair_python_requirements <- function(flair_version = NULL) {
  path <- system.file("python", "requirements.txt", package = "flaiR",
                      mustWork = TRUE)
  requirements <- trimws(readLines(path, warn = FALSE))
  requirements <- requirements[nzchar(requirements) &
                                 !startsWith(requirements, "#")]

  if (!is.null(flair_version)) {
    if (!is.character(flair_version) || length(flair_version) != 1L ||
        is.na(flair_version) ||
        !grepl("^0\\.15\\.[0-9]+$", flair_version) ||
        package_version(flair_version) < package_version("0.15.1")) {
      stop("flair_version must be a supported release (>= 0.15.1, < 0.16).",
           call. = FALSE)
    }
    requirements[startsWith(requirements, "flair[")] <-
      paste0("flair[word-embeddings]==", flair_version)
  }

  requirements
}
