test_that("flair_datasets() exposes Flair's dataset loaders", {
  skip_if_no_flair()
  datasets <- flair_datasets()
  expect_s3_class(datasets, "python.builtin.module")
  expect_true(all(c("CONLL_03", "UD_ENGLISH", "IMDB", "TREC_6") %in%
                    reticulate::py_list_attributes(datasets)))
  expect_s3_class(datasets$IMDB, "python.builtin.type")
})
