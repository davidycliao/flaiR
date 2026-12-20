test_that("flair_nn wrappers report a missing Flair as flaiR_import_error", {
  local_mocked_bindings(import = function(...) stop("ModuleNotFoundError: No module named 'flair'"))
  expect_error(flair_nn(), class = "flaiR_import_error")
  error <- expect_error(flair_nn.Classifier(), class = "flaiR_import_error")
  expect_match(conditionMessage(error), "Cannot import the Python module 'flair.nn'",
               fixed = TRUE)
})

test_that("flair_nn() exposes the abstract Classifier class", {
  skip_if_no_flair()
  flair_module <- flair_nn()
  expect_s3_class(flair_module, "python.builtin.module")
  expect_true("Classifier" %in% reticulate::py_list_attributes(flair_module))
  classifier <- flair_nn.Classifier()
  expect_s3_class(classifier, "python.builtin.type")
  expect_true("load" %in% reticulate::py_list_attributes(classifier))
})

test_that("Classifier$load() returns the concrete model class", {
  skip_if_no_flair()
  skip_if_flair_model_unavailable("pos-fast")
  tagger <- flair_nn.Classifier()$load("pos-fast")
  expect_s3_class(tagger, "flair.models.sequence_tagger_model.SequenceTagger")
  expect_identical(tagger$label_type, "pos")
})
