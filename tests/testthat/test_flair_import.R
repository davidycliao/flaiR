# .flair_import() turns a missing Flair into one actionable error.

test_that("a successful import is returned unchanged", {
  imported <- character()
  module <- list(sentinel = TRUE)
  local_mocked_bindings(import = function(name, ...) {
    imported <<- c(imported, name)
    module
  })
  expect_identical(.flair_import("flair.data"), module)
  expect_identical(imported, "flair.data")
})

test_that("a missing module becomes a flaiR_import_error with repair steps", {
  original <- simpleError("ModuleNotFoundError: No module named 'flair'")
  local_mocked_bindings(import = function(...) stop(original))
  error <- expect_error(.flair_import("flair.models"), class = "flaiR_import_error")
  message <- conditionMessage(error)
  expect_match(message, "Cannot import the Python module 'flair.models'", fixed = TRUE)
  expect_match(message, "check_flairenv()", fixed = TRUE)
  expect_match(message, "install_flair()", fixed = TRUE)
  expect_match(message, "restart R", fixed = TRUE)
  expect_match(message, "Original error: ModuleNotFoundError: No module named 'flair'",
               fixed = TRUE)
  expect_identical(error$parent, original)
})

test_that("a Python that cannot start becomes a flaiR_import_error", {
  local_mocked_bindings(import = function(...) {
    stop("Python specified in RETICULATE_PYTHON (/missing/python) does not exist")
  })
  error <- expect_error(.flair_import("flair"), class = "flaiR_import_error")
  expect_match(conditionMessage(error), "reticulate could not start Python", fixed = TRUE)
  expect_match(conditionMessage(error), "/missing/python", fixed = TRUE)
})

test_that("other errors pass through unchanged", {
  local_mocked_bindings(import = function(...) stop("an unrelated failure"))
  error <- expect_error(.flair_import("flair"), "an unrelated failure", fixed = TRUE)
  expect_false(inherits(error, "flaiR_import_error"))
})

test_that("every wrapper reports a missing Flair the same way", {
  local_mocked_bindings(import = function(...) stop("ModuleNotFoundError: No module named 'flair'"))
  wrappers <- list(
    flair_data, function() flair_data.Sentence("text"), flair_datasets,
    flair_embeddings, flair_embeddings.FlairEmbeddings, flair_embeddings.WordEmbeddings,
    flair_embeddings.TransformerWordEmbeddings,
    flair_embeddings.TransformerDocumentEmbeddings,
    flair_models, flair_models.TextClassifier, flair_models.Sequencetagger,
    flair_nn, flair_nn.Classifier, flair_splitter,
    flair_splitter.SegtokSentenceSplitter, flair_trainers, import_flair
  )
  for (wrapper in wrappers) {
    expect_error(wrapper(), class = "flaiR_import_error")
  }
})

test_that("flair_device passes the device name to torch.device", {
  flair <- new.env()
  flair$torch <- list(device = function(name) paste0("torch.device:", name))
  local_mocked_bindings(import = function(module, ...) {
    expect_identical(module, "flair")
    flair
  })
  expect_identical(flair_device("cuda:0"), "torch.device:cuda:0")
  expect_identical(flair$device, "torch.device:cuda:0")
  expect_identical(flair_device(), "torch.device:cpu")
})

# With Python ----------------------------------------------------------------------

test_that("real Python import errors are classified and kept as the parent", {
  skip_if_no_flair()
  real_import <- reticulate::import
  local_mocked_bindings(import = function(...) real_import("flair_nonexistent_module_xyz"))
  error <- expect_error(.flair_import("flair.data"), class = "flaiR_import_error")
  expect_match(conditionMessage(error), "No module named", fixed = TRUE)
  expect_s3_class(error$parent, "python.builtin.ModuleNotFoundError")

  local_mocked_bindings(import = function(...) reticulate::py_eval("int('x')"))
  expect_error(.flair_import("flair.data"), class = "python.builtin.ValueError")
})

test_that("import_flair() and flair_device() work with the installed Flair", {
  skip_if_no_flair()
  flair <- import_flair()
  expect_s3_class(flair, "python.builtin.module")
  expect_match(flair$`__version__`, "^[0-9]+\\.[0-9]+")
  previous <- flair$device
  flair_test_defer(reticulate::py_set_attr(flair, "device", previous))
  device <- flair_device("cpu")
  expect_s3_class(device, "torch.device")
  expect_identical(device$type, "cpu")
  expect_identical(import_flair()$device$type, "cpu")
})
