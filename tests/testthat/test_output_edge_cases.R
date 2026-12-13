local_output_mocks <- function(.env = parent.frame()) {
  local_mocked_bindings(
    check_prerequisites = function(...) TRUE,
    check_device = function(...) TRUE,
    flair_nn = function(...) list(Classifier = NULL),
    flair_data = function(...) list(Sentence = function(text) {
      list(text = text, labels = list())
    }),
    .package = "flaiR", .env = .env
  )
  local_mocked_bindings(
    import = function(...) list(data = list(Sentence = function(text) {
      if (identical(text, "error")) stop("synthetic tokenizer failure")
      list(get_spans = function(...) list())
    })),
    .package = "reticulate", .env = .env
  )
  list(predict = function(...) NULL, to = function(...) NULL)
}

test_that("POS missing values retain document IDs and never contain a function", {
  tagger <- local_output_mocks()
  result <- get_pos(c("hello", NA_character_), c("doc1", "doc2"),
                    tagger = tagger, show.text_id = TRUE)
  expect_identical(result$doc_id, c("doc1", "doc2"))
  expect_identical(result$text_id, c("hello", NA_character_))
  expect_true(all(is.na(result$tag)))
  hidden <- get_pos(NA_character_, "doc3", tagger = tagger)
  expect_identical(hidden$doc_id, "doc3")
  expect_true(is.na(hidden$text_id))
})

test_that("NER empty and missing texts preserve IDs and the requested text column", {
  tagger <- local_output_mocks()
  result <- get_entities(c("no entities", NA_character_), c("doc1", "doc2"),
                         tagger, show.text_id = TRUE)
  expect_identical(result$doc_id, c("doc1", "doc2"))
  expect_identical(result$text_id, c("no entities", NA_character_))
  expect_true(all(is.na(result$entity)))
  expect_type(result$score, "double")
  hidden <- get_entities("no entities", 42L, tagger)
  expect_identical(hidden$doc_id, 42L)
  expect_false("text_id" %in% names(hidden))
})

test_that("NER processing errors preserve the same output schema", {
  tagger <- local_output_mocks()
  expect_warning(
    result <- get_entities("error", "doc1", tagger, show.text_id = TRUE),
    "synthetic tokenizer failure"
  )
  expect_identical(result$doc_id, "doc1")
  expect_identical(result$text_id, "error")
  expect_true(is.na(result$entity))
})
