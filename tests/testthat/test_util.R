# Device selection --------------------------------------------------------------

# A stand-in for the torch module, so device checks run without Python.
local_fake_torch <- function(cuda = FALSE, gpus = 0L, mps = FALSE, .env = parent.frame()) {
  local_mocked_bindings(
    import = function(module, ...) {
      if (!identical(module, "torch")) stop("Unexpected import: ", module)
      list(cuda = list(is_available = function() cuda, device_count = function() gpus),
           backends = list(mps = list(is_available = function() mps)))
    }, .package = "reticulate", .env = .env
  )
}

test_that("check_device uses the CPU without importing torch", {
  local_mocked_bindings(import = function(...) stop("torch must not be imported"),
                        .package = "reticulate")
  expect_message(check_device("cpu"), "CPU is use")
  expect_identical(suppressMessages(check_device("cpu")), "cpu")
  expect_silent(device <- check_device(" CPU ", verbose = FALSE))
  expect_identical(device, "cpu")
})

test_that("check_device accepts available CUDA devices and validates the index", {
  local_fake_torch(cuda = TRUE, gpus = 1L)
  expect_message(device <- check_device("cuda:0"), "CUDA is available")
  expect_identical(device, "cuda:0")
  expect_identical(check_device("cuda", verbose = FALSE), "cuda")
  expect_warning(device <- check_device("cuda:1", verbose = FALSE), "does not exist")
  expect_identical(device, "cpu")
})

test_that("unavailable or unknown devices fall back to the CPU with a warning", {
  local_fake_torch(cuda = FALSE, mps = FALSE)
  expect_warning(device <- check_device("cuda:0"), "CUDA is not available")
  expect_identical(device, "cpu")
  expect_warning(device <- check_device("mps"), "MPS is not available")
  expect_identical(device, "cpu")
  expect_warning(device <- check_device("tpu"), "Unknown device")
  expect_identical(device, "cpu")
  local_fake_torch(mps = TRUE)
  expect_identical(check_device("mps:0", verbose = FALSE), "mps")
})

test_that("check_device rejects input that is not a single device name", {
  for (invalid in list(NA_character_, "", "  ", c("cpu", "cuda"), 1, NULL)) {
    expect_error(check_device(invalid), "device must be a single character string")
  }
})

test_that("device helpers leave objects that are not Python modules alone", {
  restore <- .use_flair_device(list(predict = function(...) NULL), "cuda:0")
  expect_type(restore, "closure")
  expect_null(restore())
  restore <- .use_flair_device(list(predict = function(...) NULL), NULL)
  expect_null(restore())
  expect_null(.module_device(list()))
})

test_that("with device = NULL the model stays put and flair.device follows it", {
  skip_if_no_flair()
  flair <- reticulate::import("flair")
  torch <- reticulate::import("torch")
  previous <- flair$device
  flair_test_defer(reticulate::py_set_attr(flair, "device", previous))
  model <- torch$nn$Linear(2L, 2L)
  # A device descriptor that is never used for computation.
  reticulate::py_set_attr(flair, "device", torch$device("cuda:3"))

  restore <- .use_flair_device(model, NULL)
  expect_identical(flair$device$type, "cpu")
  expect_identical(.module_device(model)$type, "cpu")
  restore()
  expect_identical(flair$device$type, "cuda")
  expect_identical(as.integer(flair$device$index), 3L)
  expect_identical(.module_device(model)$type, "cpu")

  restore <- .use_flair_device(model, "cpu")
  expect_identical(flair$device$type, "cpu")
  restore()
  expect_identical(flair$device$type, "cuda")
})

test_that("the tagger's own label type is used, with a fallback", {
  expect_identical(.tagger_label_type(list(label_type = "ner-onto"), "ner"), "ner-onto")
  expect_identical(.tagger_label_type(list(tag_type = "upos"), "ner"), "upos")
  expect_identical(.tagger_label_type(list(), "ner"), "ner")
  expect_identical(.tagger_label_type(list(label_type = NA_character_), "ner"), "ner")
  expect_identical(.tagger_label_type(list(label_type = ""), NA_character_), NA_character_)
})

# Argument checks ---------------------------------------------------------------

test_that("check_batch_size accepts only a single positive whole number", {
  for (valid in list(1, 5L, 32)) expect_silent(check_batch_size(valid))
  for (invalid in list("1", 0, -1, 1.5, NA_real_, NA_integer_, Inf, c(2, 3), NULL)) {
    expect_error(check_batch_size(invalid),
                 "Invalid batch size. It must be a positive integer.", fixed = TRUE)
  }
})

test_that("check_texts_and_ids validates texts and auto-assigns missing doc_ids", {
  expect_error(check_texts_and_ids(NULL, NULL), "The texts cannot be NULL or empty.")
  expect_error(check_texts_and_ids(NULL, c("id1", "id2")), "The texts cannot be NULL or empty.")
  expect_error(check_texts_and_ids(character(0), c("id1", "id2")), "The texts cannot be NULL or empty.")
  expect_warning(res <- check_texts_and_ids(c("text1", "text2"), NULL),
                 "doc_ids is NULL. Auto-assigning doc_ids.")
  expect_equal(res$doc_ids, 1:2)
  expect_error(check_texts_and_ids(c("text1", "text2"), "id1"),
               "The lengths of texts and doc_ids do not match.")
  expect_silent(res <- check_texts_and_ids(c("text1", "text2"), c("id1", "id2")))
  expect_equal(res$texts, c("text1", "text2"))
  expect_equal(res$doc_ids, c("id1", "id2"))
})

test_that("check_show.text_id accepts only a non-missing logical value", {
  expect_silent(check_show.text_id(TRUE))
  expect_silent(check_show.text_id(FALSE))
  for (invalid in list("not logical", 10, NULL, NA)) {
    expect_error(check_show.text_id(invalid), "should be a non-NA logical value")
  }
})

test_that("check_and_gc collects garbage on request with an optional message", {
  expect_silent(check_and_gc(FALSE))
  expect_message(check_and_gc(TRUE), "Garbage collection after processing all texts")
  expect_message(check_and_gc(TRUE, msg = "custom note"), "custom note")
  expect_silent(check_and_gc(TRUE, msg = NULL))
  for (invalid in list("not logical", 10, NULL, NA, c(TRUE, FALSE))) {
    expect_error(check_and_gc(invalid), "should be a logical value")
  }
})

test_that("check_language_supported stops for unsupported languages", {
  expect_no_error(check_language_supported("en", c("en", "de", "fr")))
  expect_error(check_language_supported("abc", c("en", "de", "fr")),
               "Unsupported language. Supported languages are: en, de, fr.", fixed = TRUE)
})

test_that("check_prerequisites reports a missing Flair with repair steps", {
  local_mocked_bindings(py_module_available = function(module) FALSE, .package = "reticulate")
  expect_error(check_prerequisites(), "Cannot import Flair in the selected Python environment")
  expect_error(check_prerequisites(), "check_flairenv()", fixed = TRUE)
  expect_false(check_flair_installed())
  local_mocked_bindings(py_module_available = function(module) TRUE, .package = "reticulate")
  expect_true(check_prerequisites())
  expect_true(check_flair_installed())
})

# Flair cache -------------------------------------------------------------------

local_flair_cache <- function(files = c("models/ner/model.pt", "embeddings/glove.gensim"),
                              .env = parent.frame()) {
  cache <- file.path(local_flair_tempdir(.env), "flair-cache")
  for (file in files) {
    dir.create(dirname(file.path(cache, file)), recursive = TRUE, showWarnings = FALSE)
    writeLines("x", file.path(cache, file))
  }
  local_flair_envvars(FLAIR_CACHE_ROOT = cache, .env = .env)
  cache
}

test_that("the cache folder follows FLAIR_CACHE_ROOT, or .flair in the home folder", {
  cache <- local_flair_cache()
  expect_identical(.flair_cache_dir(), cache)
  home <- local_flair_tempdir()
  local_flair_envvars(FLAIR_CACHE_ROOT = NA, HOME = home, USERPROFILE = home)
  expect_identical(normalizePath(dirname(.flair_cache_dir()), winslash = "/"),
                   normalizePath(home, winslash = "/"))
  expect_identical(basename(.flair_cache_dir()), ".flair")
})

test_that("show_flair_cache lists the cache without changing it", {
  cache <- local_flair_cache()
  output <- capture_output(listing <- show_flair_cache())
  expect_match(output, "Contents in flair cache directory", fixed = TRUE)
  expect_s3_class(listing, "data.frame")
  expect_setequal(basename(listing$FilePath), c("model.pt", "glove.gensim"))
  expect_true(dir.exists(cache))
  expect_length(list.files(cache, recursive = TRUE), 2L)

  unlink(file.path(cache, c("models", "embeddings")), recursive = TRUE)
  expect_output(expect_null(show_flair_cache()), "No contents")
  unlink(cache, recursive = TRUE)
  expect_output(expect_null(show_flair_cache()), "does not exist")
})

test_that("clear_flair_cache deletes the .flair folder and returns NULL invisibly", {
  home <- local_flair_tempdir()
  cache <- file.path(home, ".flair")
  dir.create(file.path(cache, "models"), recursive = TRUE)
  writeLines("x", file.path(cache, "models", "model.pt"))
  writeLines("x", file.path(cache, "other.txt"))
  local_flair_envvars(FLAIR_CACHE_ROOT = NA, HOME = home, USERPROFILE = home)
  guarded <- clear_flair_cache
  environment(guarded) <- list2env(
    list(.flair_cache_dir = function() cache),
    parent = environment(clear_flair_cache)
  )
  output <- capture_output(result <- withVisible(guarded()))
  expect_null(result$value)
  expect_false(result$visible)
  expect_false(dir.exists(cache))
  expect_true(dir.exists(home))
  expect_match(output, "has been cleared", fixed = TRUE)
  output <- capture_output(result <- withVisible(guarded()))
  expect_null(result$value)
  expect_false(result$visible)
  expect_match(output, "does not exist", fixed = TRUE)
})

test_that("clear_flair_cache deletes only Flair's folders in FLAIR_CACHE_ROOT", {
  cache <- local_flair_cache(c("models/ner/model.pt", "embeddings/glove.gensim",
                               "datasets/conll/train.txt", "notes/thesis.txt",
                               "keep.txt"))
  output <- capture_output(result <- withVisible(clear_flair_cache()))
  expect_null(result$value)
  expect_false(result$visible)
  expect_match(output, "has been cleared", fixed = TRUE)
  expect_false(any(dir.exists(file.path(cache, c("models", "embeddings", "datasets")))))
  expect_true(file.exists(file.path(cache, "notes", "thesis.txt")))
  expect_true(file.exists(file.path(cache, "keep.txt")))
  expect_output(clear_flair_cache(), "No files", fixed = TRUE)
  expect_true(file.exists(file.path(cache, "keep.txt")))
})

test_that("clear_flair_cache refuses a home folder, a folder containing one, or the working directory", {
  # FLAIR_CACHE_ROOT names a temporary home folder, its parent or the working
  # directory; unlink() is replaced so that nothing can be deleted even if the
  # guard failed.
  homes <- local_flair_tempdir()
  home <- file.path(homes, "me")
  dir.create(file.path(home, "models"), recursive = TRUE)
  writeLines("keep", file.path(home, "models", "keep.txt"))
  guarded <- clear_flair_cache
  environment(guarded) <- list2env(
    list(unlink = function(...) stop("unlink() must not be reached")),
    parent = environment(clear_flair_cache)
  )
  for (root in c(home, homes, file.path(home, "."))) {
    local_flair_envvars(HOME = home, FLAIR_CACHE_ROOT = root)
    expect_error(guarded(), "it will not be deleted", fixed = TRUE)
  }
  project <- file.path(home, "project")
  dir.create(file.path(project, "models"), recursive = TRUE)
  local_flair_envvars(HOME = local_flair_tempdir(), FLAIR_CACHE_ROOT = ".")
  local_flair_dir(project)
  expect_error(guarded(), "is a root folder, or is or contains a home folder or the working directory",
               fixed = TRUE)
  expect_true(file.exists(file.path(home, "models", "keep.txt")))
  expect_true(dir.exists(file.path(project, "models")))
})

# Functions that need Python and Flair ------------------------------------------

test_that("Python and the Flair version are reported from the running interpreter", {
  skip_if_no_flair()
  expect_true(check_python_installed())
  version <- get_flair_version()
  expect_type(version, "character")
  expect_match(version, "^[0-9]+\\.[0-9]+")
  expect_true(check_flair_installed())
  expect_true(check_prerequisites())
})
