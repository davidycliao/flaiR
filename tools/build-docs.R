#!/usr/bin/env Rscript
# Safe website build: articles are static Markdown; reference examples never run.
args <- commandArgs(trailingOnly = TRUE)
script <- sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE)[1])
root <- normalizePath(file.path(dirname(script), ".."), mustWork = TRUE)
readme_source <- file.path(root, "README.Rmd")
readme_markdown <- file.path(root, "README.md")
if (file.exists(readme_source) && (!file.exists(readme_markdown) ||
    file.info(readme_source)$mtime > file.info(readme_markdown)$mtime)) {
  stop("README.Rmd is newer than README.md. Render README.Rmd with the project's ",
       "safe, non-executing settings before building the website; this script ",
       "deliberately does not execute README code.")
}
value <- function(flag, default = NULL) {
  hit <- grep(paste0("^", flag, "="), args, value = TRUE)
  if (length(hit)) sub(paste0("^", flag, "="), "", hit[[1]]) else default
}
scratch <- Sys.getenv("TMPDIR", unset = "/tmp")
output <- value("--output", tempfile("flair-docs-site-", tmpdir = scratch))
output <- normalizePath(output, mustWork = FALSE)
baseline <- normalizePath(value("--baseline", file.path(root, "docs")), mustWork = FALSE)
if (dir.exists(output) && length(list.files(output, all.files = TRUE, no.. = TRUE))) {
  stop("Output must be a new or empty directory; build to a temporary path first: ", output)
}
python <- Sys.which(value("--python", "python3"))
if (!nzchar(python)) stop("Python 3 is needed for the static HTML audit.")
required <- c("pkgdown", "rmarkdown", "xml2")
for (p in required) if (!requireNamespace(p, quietly = TRUE)) stop("Missing R package: ", p)
if (packageVersion("pkgdown") < "2.2.0") stop("pkgdown >= 2.2.0 is required.")
helper <- file.path(root, "tools", "docs_site.py")
run_python <- function(...) {
  status <- system2(python, shQuote(c(helper, ...)))
  if (!identical(status, 0L)) stop("Static documentation step failed: ", paste(..., collapse = " "))
}
check <- system2(python, c("-c", shQuote("import lxml")), stdout = TRUE, stderr = TRUE)
if (!is.null(attr(check, "status"))) {
  stop("Install tools/requirements-docs.txt into the Python used for this build.")
}
finish_site <- function(pkg, reports) {
  nojekyll <- file.path(pkg$dst_path, ".nojekyll")
  if (!file.exists(nojekyll)) invisible(file.create(nojekyll))
  jsonlite::write_json(unname(pkg$meta$redirects),
                      file.path(pkg$dst_path, "required-redirects.json"),
                      auto_unbox = TRUE, pretty = TRUE)
  pkgdown:::build_redirects(pkg)
  run_python("normalize", pkg$dst_path, "--report", file.path(reports, "link-normalization.json"))
  pkgdown:::build_sitemap(pkg)
  pkgdown::build_search(pkg)
  run_python("audit", pkg$dst_path, "--report", file.path(reports, "site-audit.json"))
}
refresh <- value("--refresh-only")
if (!is.null(refresh)) {
  refresh <- normalizePath(refresh, mustWork = TRUE)
  pkg <- pkgdown::as_pkgdown(root, override = list(destination = refresh))
  finish_site(pkg, refresh)
  message("Refreshed and validated redirects/search/sitemap in: ", refresh)
  quit(status = 0L)
}
stage <- tempfile("flair-docs-build-", tmpdir = scratch)
dir.create(stage)
pkg_root <- file.path(stage, "flaiR")
dir.create(pkg_root)
message("Source: ", root, "\nStaging: ", stage, "\nOutput: ", output)
copy_contents <- function(src, dst) {
  dir.create(dst, recursive = TRUE, showWarnings = FALSE)
  files <- list.files(src, full.names = TRUE, all.files = TRUE, no.. = TRUE)
  if (length(files) && !all(file.copy(files, dst, recursive = TRUE))) stop("Could not copy ", src)
}
for (name in c("DESCRIPTION", "NAMESPACE", "LICENSE", "NEWS.md", "README.md", "_pkgdown.yml")) {
  if (!file.copy(file.path(root, name), pkg_root)) stop("Could not copy ", name)
}
for (name in c("R", "man", "data", "inst", "pkgdown")) {
  copy_contents(file.path(root, name), file.path(pkg_root, name))
}
# The package has no executable build hooks in this staging area. Selecting a
# nonexistent Python additionally makes accidental NLP calls fail immediately.
Sys.setenv(
  RETICULATE_PYTHON = file.path(stage, "python-disabled-for-documentation"),
  RETICULATE_USE_MANAGED_VENV = "no", UV_OFFLINE = "1",
  HF_HUB_OFFLINE = "1", TRANSFORMERS_OFFLINE = "1",
  RENV_CONFIG_AUTOLOADER_ENABLED = "false"
)
preservation <- file.path(stage, "historical-output-report.json")
run_python("prepare", "--source", root, "--baseline", baseline,
           "--stage", pkg_root, "--report", preservation)
pkg <- pkgdown::as_pkgdown(pkg_root)
stopifnot(pkg$development$mode == "unreleased", !pkg$development$in_dev)
pkgdown::init_site(pkg)
pkgdown::build_home(pkg, preview = FALSE)
pkgdown::build_reference(pkg, lazy = FALSE, examples = FALSE, run_dont_run = FALSE,
                        preview = FALSE, devel = TRUE)
pkgdown:::build_articles_index(pkg)
for (name in pkg$vignettes$name) {
  pkgdown::build_article(name, pkg = pkg, lazy = FALSE, new_process = FALSE)
}
pkgdown::build_news(pkg, preview = FALSE)
audit_report <- file.path(stage, "site-audit.json")
finish_site(pkg, stage)
# Do not publish invalid output or replace the source website automatically.
copy_contents(pkg$dst_path, output)
for (file in c(preservation, audit_report, file.path(stage, "link-normalization.json"))) {
  file.copy(file, output)
}
message("Validated site written to: ", output)
message("Review the site and JSON reports before copying it to docs/ or publishing.")
