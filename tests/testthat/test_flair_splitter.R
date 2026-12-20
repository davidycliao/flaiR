test_that("flair_splitter() exposes the sentence splitters", {
  skip_if_no_flair()
  splitter_module <- flair_splitter()
  expect_s3_class(splitter_module, "python.builtin.module")
  expect_true("SegtokSentenceSplitter" %in% reticulate::py_list_attributes(splitter_module))
})

test_that("SegtokSentenceSplitter splits a text into Flair sentences", {
  skip_if_no_flair()
  splitter <- flair_splitter.SegtokSentenceSplitter()
  expect_s3_class(splitter, "flair.splitter.SegtokSentenceSplitter")
  sentences <- splitter$split("First sentence. Second sentence.")
  expect_length(sentences, 2L)
  expect_s3_class(sentences[[1L]], "flair.data.Sentence")
  expect_identical(sentences[[2L]]$to_plain_string(), "Second sentence.")
})
