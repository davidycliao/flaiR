test_that("flair_trainers() exposes Flair's ModelTrainer class", {
  skip_if_no_flair()
  trainers <- flair_trainers()
  expect_s3_class(trainers, "python.builtin.module")
  expect_true("ModelTrainer" %in% reticulate::py_list_attributes(trainers))
  expect_s3_class(trainers$ModelTrainer, "python.builtin.type")
})
