#!/usr/bin/env Rscript
# Exercise the installed R/Python bridge without downloading or training models.
main <- function() {
  args <- commandArgs(trailingOnly = TRUE)
  if ("--help" %in% args) {
    cat("Usage: Rscript --vanilla tools/check-installation.R",
        "[--python=/path/to/python | --managed] [--profile=auto|modern|legacy]",
        "[--device=cpu|mps|cuda:0]\n",
        "Uses the installed flaiR package. Without --python or --managed,",
        "reticulate's normal discovery selects Python: RETICULATE_PYTHON, an",
        "active VIRTUAL_ENV, a venv/.venv in the working directory, an r-flair",
        "environment or ~/.virtualenvs/r-reticulate come before the managed",
        "environment. Pass --managed to test what a new user gets; the managed",
        "environment may then be prepared on first use (network access).",
        "No model is loaded.\n")
    return(0L)
  }
  if (any(args != "--managed" & !grepl("^--(python|device|profile)=.+$", args))) {
    stop("Unknown or empty argument; use --help.", call. = FALSE)
  }
  value <- function(name, default = NULL) {
    values <- args[startsWith(args, paste0("--", name, "="))]
    if (length(values) > 1L) stop("Specify --", name, " only once.", call. = FALSE)
    if (length(values)) substring(values, nchar(name) + 4L) else default
  }
  python <- value("python")
  profile <- value("profile")
  if (!is.null(profile)) {
    if (!profile %in% c("auto", "modern", "legacy")) {
      stop("Use --profile=auto, modern, or legacy.", call. = FALSE)
    }
    options(flaiR.python_profile = profile)
  }
  managed <- sum(args == "--managed")
  if (managed > 1L || (managed == 1L && !is.null(python))) {
    stop("Choose either --python or --managed, once.", call. = FALSE)
  }
  device <- value("device", "cpu")
  if (!grepl("^(cpu|mps(:0)?|cuda(:[0-9]+)?)$", device)) {
    stop("Use cpu, mps, mps:0, cuda, or cuda:<device index>.", call. = FALSE)
  }
  if (managed == 1L) {
    Sys.unsetenv(c("RETICULATE_PYTHON", "RETICULATE_PYTHON_ENV"))
    Sys.setenv(RETICULATE_USE_MANAGED_VENV = "yes")
  } else if (!is.null(python)) {
    Sys.setenv(RETICULATE_PYTHON = path.expand(python))
  }
  Sys.setenv(HF_HUB_OFFLINE = "1", TRANSFORMERS_OFFLINE = "1",
             TOKENIZERS_PARALLELISM = "false")
  if (!requireNamespace("flaiR", quietly = TRUE)) {
    stop("Install flaiR before running this check.", call. = FALSE)
  }
  cat("R:", as.character(getRversion()), "(", R.version$arch, ")\n")
  cat("flaiR:", as.character(utils::packageVersion("flaiR")),
      "at", find.package("flaiR"), "\n")
  cat("Selection:", if (managed == 1L) "managed" else if (!is.null(python)) python else
    "automatic discovery", "\n")
  if (managed == 0L && is.null(python)) {
    local <- c("venv", "virtualenv", ".venv", ".virtualenv")
    local <- local[dir.exists(local)]
    if (nzchar(Sys.getenv("VIRTUAL_ENV")) || length(local)) {
      cat("Note: automatic discovery uses",
          if (nzchar(Sys.getenv("VIRTUAL_ENV"))) "the active VIRTUAL_ENV" else
            paste0("./", local[[1L]]),
          "before the managed environment; pass --managed to test what a new",
          "user gets.\n")
    }
  }
  selected <- flaiR::check_flairenv()
  cat("Profile:", selected$profile, "(Python", selected$python_requirement, ")\n")
  cat("Python:", selected$path, "(", selected$python_version, ")\n")
  if (!is.null(selected$selection)) cat("Selected because:", selected$selection, "\n")
  if (!isTRUE(selected$status)) stop(selected$message, call. = FALSE)
  platform <- reticulate::import("platform")
  cat("Python runtime:", platform$python_version(), "(", platform$machine(), ")\n")
  cat("Dependencies:", paste(paste0(names(selected$versions), "=",
                                      unlist(selected$versions)), collapse = ", "), "\n")
  torch <- reticulate::import("torch")
  cuda <- isTRUE(torch$cuda$is_available())
  mps <- tryCatch(isTRUE(torch$backends$mps$is_available()), error = function(e) FALSE)
  cat("Available accelerators: CUDA=", cuda, ", MPS=", mps, "\n", sep = "")
  if (startsWith(device, "cuda") && !cuda) {
    stop("CUDA is unavailable in this Python build or on this machine; use --device=cpu to check CPU installation.",
         call. = FALSE)
  }
  if (startsWith(device, "mps") && !mps) {
    stop("MPS is unavailable in this Python build or on this machine; use --device=cpu to check CPU installation.",
         call. = FALSE)
  }
  flaiR::flair_device(device)
  sentence <- flaiR::flair_data.Sentence("Flair is ready.")
  stopifnot(length(sentence$tokens) == 4L)
  splitter <- flaiR::flair_splitter.SegtokSentenceSplitter()
  stopifnot(length(splitter$split("First sentence. Second sentence.")) == 2L)
  for (token in sentence$tokens) {
    token$set_embedding("installation-check", torch$tensor(c(1, 2), device = device))
  }
  embeddings <- flaiR::process_embeddings(sentence)
  stopifnot(identical(dim(embeddings), c(4L, 2L)),
            all(embeddings[, 1L] == 1), all(embeddings[, 2L] == 2))
  cat("PASS: environment, tokenization, sentence splitting, and embedding conversion on",
      device, "\n")
  0L
}
status <- tryCatch(main(), error = function(e) {
  cat("FAIL:", conditionMessage(e), "\n", file = stderr())
  1L
})
quit(status = status)
