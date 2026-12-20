test_that("flair_data.Sentence rejects several texts before using Python", {
  local_mocked_bindings(.flair_import = function(...) stop("Python must not be used"))
  expect_error(flair_data.Sentence(c("I love Berlin.", "Paris is nice.")),
               "single character string", fixed = TRUE)
  expect_error(flair_data.Sentence(c("a", "b")), "lapply(texts, flair_data.Sentence)",
               fixed = TRUE)
  expect_error(flair_data.Sentence(character(0)), "length 0", fixed = TRUE)
})

test_that("flair_data() exposes Flair's Sentence class", {
  skip_if_no_flair()
  module <- flair_data()
  expect_s3_class(module, "python.builtin.module")
  expect_true(reticulate::py_has_attr(module, "Sentence"))
  expect_true(reticulate::py_has_attr(module, "Token"))
})

test_that("flair_data.Sentence tokenizes one text", {
  skip_if_no_flair()
  sentence <- flair_data.Sentence("This is a sample sentence.")
  expect_s3_class(sentence, "flair.data.Sentence")
  tokens <- vapply(sentence$tokens, function(token) token$text, character(1))
  expect_identical(tokens, c("This", "is", "a", "sample", "sentence", "."))

  empty <- suppressWarnings(flair_data.Sentence(""))
  expect_s3_class(empty, "flair.data.Sentence")
  expect_length(empty$tokens, 0L)
})

test_that("a list of strings is passed to Flair as pre-tokenized text", {
  skip_if_no_flair()
  # Flair's tokenizer splits "can't" and "go."; pre-tokenized input is kept.
  tokenized <- flair_data.Sentence("I can't go.")
  expect_gt(length(tokenized$tokens), 3L)
  sentence <- flair_data.Sentence(list("I", "can't", "go."))
  tokens <- vapply(sentence$tokens, function(token) token$text, character(1))
  expect_identical(tokens, c("I", "can't", "go."))
})

test_that("input that is neither text nor tokens is rejected", {
  skip_if_no_flair()
  expect_error(flair_data.Sentence(123))
  expect_error(flair_data.Sentence(NULL))
})
