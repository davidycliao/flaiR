# Tag dictionaries without Python ---------------------------------------------------

conll_tags <- c("<unk>", "O", "S-ORG", "S-MISC", "B-PER", "E-PER", "S-LOC",
                "B-ORG", "E-ORG", "I-PER", "S-PER", "B-MISC", "I-MISC", "E-MISC",
                "I-ORG", "B-LOC", "E-LOC", "I-LOC", "<START>", "<STOP>")
ontonotes_tags <- c("<unk>", "O", "S-PERSON", "B-PERSON", "E-PERSON", "S-PERCENT",
                    "B-PERCENT", "S-QUANTITY", "S-GPE", "S-LOC", "S-DATE", "S-NEWTYPE")

fake_tagger <- function(tags) {
  list(label_dictionary = list(get_items = function() tags))
}

local_fake_sequence_tagger <- function(tags, load_error = NULL, .env = parent.frame()) {
  local_mocked_bindings(
    flair_models = function() list(SequenceTagger = list(load = function(name) {
      if (!is.null(load_error)) stop(load_error)
      fake_tagger(tags)
    })),
    .package = "flaiR", .env = .env
  )
}

test_that("get_tagger_tags groups tags by their exact entity label", {
  conll <- get_tagger_tags(fake_tagger(conll_tags))
  expect_identical(conll$all, conll_tags)
  expect_setequal(conll$person, c("B-PER", "E-PER", "I-PER", "S-PER"))
  expect_setequal(conll$location, c("S-LOC", "B-LOC", "E-LOC", "I-LOC"))
  expect_setequal(conll$special, c("<unk>", "O", "<START>", "<STOP>"))
  expect_length(conll$misc, 4L)

  onto <- get_tagger_tags(fake_tagger(ontonotes_tags))
  expect_setequal(onto$person, c("S-PERSON", "B-PERSON", "E-PERSON"))
  expect_false(any(grepl("PERCENT", onto$person, fixed = TRUE)))
  # GPE is not a location in get_tagger_tags(); it is available in $all.
  expect_identical(onto$location, "S-LOC")
  expect_true("S-GPE" %in% onto$all)
})

test_that("load_tagger_ner prints its tag table as messages only", {
  local_fake_sequence_tagger(ontonotes_tags)
  output <- capture_output(messages <- capture_messages(tagger <- load_tagger_ner("onto")))
  expect_identical(output, "")
  messages <- paste(messages, collapse = "")
  expect_match(messages, "Model: onto", fixed = TRUE)
  expect_match(messages, "Person\\s*: S-PERSON, B-PERSON, E-PERSON\n")
  expect_match(messages, "Numbers\\s*: S-PERCENT, B-PERCENT, S-QUANTITY")
  expect_match(messages, "Location\\s*: S-GPE, S-LOC")
  expect_match(messages, "Other\\s*: S-NEWTYPE")
  expect_identical(tagger$label_dictionary$get_items(), ontonotes_tags)
  expect_silent(suppressMessages(load_tagger_ner("onto")))
  expect_silent(load_tagger_ner("onto", show_tags = FALSE))

  local_fake_sequence_tagger(conll_tags)
  messages <- paste(capture_messages(load_tagger_ner()), collapse = "")
  expect_match(messages, "Person\\s*: B-PER, E-PER, I-PER, S-PER\n")
  expect_match(messages, "Model: ner", fixed = TRUE)
})

test_that("load_tagger_ner reports model loading errors with their cause", {
  local_fake_sequence_tagger(conll_tags, load_error = "no such model")
  expect_error(load_tagger_ner("not-a-model", show_tags = FALSE),
               "Error loading model: not-a-model")
  expect_error(load_tagger_ner("not-a-model", show_tags = FALSE), "no such model")
})

test_that("load_tagger_pos prints the loading message and an optional tag table", {
  pos_tags <- c("<unk>", "NN", "NNP", "VBZ", "JJ", "DT", "IN", ".", "CD")
  local_mocked_bindings(
    .flair_import = function(module) {
      expect_identical(module, "flair.nn")
      list(Classifier = list(load = function(name) fake_tagger(pos_tags)))
    }
  )
  output <- capture_output(messages <- capture_messages(load_tagger_pos()))
  expect_identical(output, "")
  messages <- paste(messages, collapse = "")
  expect_match(messages, "Loading POS tagger model: pos-fast", fixed = TRUE)
  expect_match(messages, "Nouns:\\s+NN, NNP")
  expect_match(messages, "Verbs:\\s+VBZ")
  messages <- capture_messages(load_tagger_pos("upos-fast", show_tags = FALSE))
  expect_identical(messages, "Loading POS tagger model: upos-fast\n")
  messages <- capture_messages(load_tagger_pos(NULL, show_tags = FALSE))
  expect_identical(messages, c("Model name not specified. Using default 'pos-fast' model.\n",
                               "Loading POS tagger model: pos-fast\n"))
})

test_that("the loaders report a missing Flair as an import error, not a model problem", {
  local_mocked_bindings(import = function(...) stop("ModuleNotFoundError: No module named 'flair'"))
  error <- expect_error(load_tagger_ner("ner"), class = "flaiR_import_error")
  expect_false(grepl("Internet connection", conditionMessage(error), fixed = TRUE))
  error <- expect_error(load_tagger_pos("pos-fast"), class = "flaiR_import_error")
  expect_false(grepl("Internet connection", conditionMessage(error), fixed = TRUE))
})

# With Python ----------------------------------------------------------------------

test_that("flair_models() exposes the model classes", {
  skip_if_no_flair()
  models <- flair_models()
  expect_s3_class(models, "python.builtin.module")
  expect_true(all(c("TextClassifier", "SequenceTagger") %in%
                    reticulate::py_list_attributes(models)))
})

test_that("flair_models.Sequencetagger and TextClassifier return classes", {
  skip_if_no_flair()
  sequence_tagger <- flair_models.Sequencetagger()
  expect_s3_class(sequence_tagger, "python.builtin.type")
  expect_true(all(c("load", "predict") %in% reticulate::py_list_attributes(sequence_tagger)))
  text_classifier <- flair_models.TextClassifier()
  expect_s3_class(text_classifier, "python.builtin.type")
  expect_true("load" %in% reticulate::py_list_attributes(text_classifier))
})

test_that("a pretrained text classifier predicts a label through predict_label()", {
  classifier <- flair_test_model("sentiment", "classifier")
  expect_s3_class(classifier, "flair.models.text_classification_model.TextClassifier")
  result <- predict_label("I love this movie.", classifier)
  expect_true(result$label %in% c("POSITIVE", "NEGATIVE"))
  expect_true(result$score > 0 && result$score <= 1)
  expect_identical(result$token_number, 5L)
  expect_error(predict_label(c("I love it.", "I hate it."), classifier),
               "single, non-missing character string", fixed = TRUE)
})

test_that("get_tagger_tags reads the dictionary of a pretrained NER model", {
  tagger <- flair_test_model("ner", "ner")
  tags <- get_tagger_tags(tagger)
  expect_setequal(tags$person, c("B-PER", "E-PER", "I-PER", "S-PER"))
  expect_true(all(c("S-LOC", "S-ORG", "S-MISC") %in% tags$all))
})
