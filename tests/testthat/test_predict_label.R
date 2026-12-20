local_prediction_fixture <- function(labels, .env = parent.frame()) {
  local_mocked_bindings(
    import = function(...) list(data = list(Sentence = structure(
      function(...) stop("Existing sentence should be reused"),
      class = "python.builtin.type"
    ))), .package = "reticulate", .env = .env
  )
  predicted <- FALSE
  classifier <- structure(list(
    label_type = "sentiment",
    predict = function(sentence) { predicted <<- TRUE; invisible(NULL) }
  ), class = "flair.models.text_classification_model.TextClassifier")
  sentence <- structure(list(
    tokens = list("hello"),
    labels = list(list(value = "NN", score = 1)),
    get_labels = function(label_type) {
      expect_true(predicted)
      expect_identical(label_type, "sentiment")
      labels
    }
  ), class = "flair.data.Sentence")
  list(classifier = classifier, sentence = sentence)
}

test_that("prediction uses the classifier layer when the sentence has POS labels", {
  fixture <- local_prediction_fixture(list(list(value = "NEGATIVE", score = 0.8)))
  result <- predict_label(NULL, fixture$classifier, sentence = fixture$sentence)
  expect_identical(result, list(label = "NEGATIVE", score = 0.8, token_number = 1L))
})

test_that("other annotation layers do not conceal missing prediction labels", {
  fixture <- local_prediction_fixture(list())
  expect_error(predict_label(NULL, fixture$classifier, sentence = fixture$sentence),
               "No prediction labels generated", fixed = TRUE)
})

test_that("predict_label requires one non-missing text before creating a Sentence", {
  local_mocked_bindings(
    import = function(...) list(data = list(Sentence = structure(
      function(...) stop("No Sentence should be created"),
      class = "python.builtin.type"
    ))), .package = "reticulate"
  )
  classifier <- structure(list(), class = "flair.models.text_classification_model.TextClassifier")
  for (text in list(c("a", "b"), NA_character_, 42, list("a"))) {
    expect_error(predict_label(text, classifier),
                 "single, non-missing character string", fixed = TRUE)
  }
  expect_error(predict_label("a", NULL), "Invalid or missing classifier", fixed = TRUE)
  expect_error(predict_label("a", list()), "Invalid or missing classifier", fixed = TRUE)
  expect_error(predict_label(NULL, classifier, sentence = NULL),
               "Either text or sentence must be provided", fixed = TRUE)
  expect_error(predict_label(NULL, classifier, sentence = list(tokens = list("a"))),
               "Must be a Flair Sentence instance", fixed = TRUE)
})
