# Test doubles -------------------------------------------------------------------
# A fake Sentence and tagger. The tagger records each predict() call; every
# capitalised word of a predicted text is reported as one entity.

local_entity_doubles <- function(fail_text = NULL, label_type = NULL,
                                 .env = parent.frame()) {
  trace <- new.env(parent = emptyenv())
  trace$predict_calls <- list()
  trace$label_types <- character()
  make_sentence <- function(text) {
    sentence <- new.env(parent = emptyenv())
    sentence$text <- text
    sentence$predicted <- FALSE
    sentence$get_spans <- function(type) {
      trace$label_types <- c(trace$label_types, type)
      if (!sentence$predicted) stop("get_spans() called before predict()")
      words <- strsplit(text, " ", fixed = TRUE)[[1L]]
      words <- words[grepl("^[A-Z]", words)]
      lapply(words, function(word) list(text = word, get_label = function(type) {
        trace$label_types <- c(trace$label_types, type)
        list(value = "ENT", score = 0.5)
      }))
    }
    sentence
  }
  local_mocked_bindings(check_prerequisites = function(...) TRUE,
                        .package = "flaiR", .env = .env)
  local_mocked_bindings(
    import = function(module, ...) list(data = list(Sentence = make_sentence)),
    .package = "reticulate", .env = .env
  )
  tagger <- list(
    predict = function(sentences, mini_batch_size = NULL) {
      if (is.environment(sentences)) sentences <- list(sentences)
      texts <- vapply(sentences, function(sentence) sentence$text, character(1))
      trace$predict_calls[[length(trace$predict_calls) + 1L]] <-
        list(texts = texts, mini_batch_size = mini_batch_size)
      if (!is.null(fail_text) && fail_text %in% texts) stop("synthetic prediction failure")
      for (sentence in sentences) sentence$predicted <- TRUE
      invisible(NULL)
    },
    to = function(...) NULL,
    label_type = label_type
  )
  list(tagger = tagger, trace = trace)
}

# Argument checks without Python --------------------------------------------------

test_that("get_entities validates its arguments before using the tagger", {
  doubles <- local_entity_doubles()
  tagger <- doubles$tagger
  expect_error(get_entities(character(0), tagger = tagger),
               "The texts cannot be NULL or empty.")
  expect_error(get_entities(c("text1", "text2"), "doc1", tagger),
               "The lengths of texts and doc_ids do not match.")
  for (invalid in list(0, NA_real_, Inf, c(2, 3), "5")) {
    expect_error(get_entities("text", "doc1", tagger, batch_size = invalid),
                 "Invalid batch size. It must be a positive integer.", fixed = TRUE)
  }
  expect_error(get_entities("text", "doc1", tagger, show.text_id = NA),
               "should be a non-NA logical value")
  expect_error(get_entities("text", "doc1", NULL), "Tagger cannot be NULL")
  expect_error(get_entities("text", "doc1", list(predict = function(...) NULL)),
               "Missing required methods: to")
  expect_length(doubles$trace$predict_calls, 0L)
})

test_that("texts are predicted in batches of batch_size in one call per batch", {
  doubles <- local_entity_doubles()
  texts <- c("Alpha one", "Beta two", "Gamma three", "Delta four", "Epsilon five")
  expect_silent(result <- get_entities(texts, paste0("d", 1:5), doubles$tagger,
                                       batch_size = 2))
  calls <- doubles$trace$predict_calls
  expect_length(calls, 3L)
  expect_identical(lengths(lapply(calls, `[[`, "texts")), c(2L, 2L, 1L))
  expect_true(all(vapply(calls, function(call) identical(call$mini_batch_size, 2L), logical(1))))
  expect_setequal(unlist(lapply(calls, `[[`, "texts")), texts)
  expect_identical(result$entity, c("Alpha", "Beta", "Gamma", "Delta", "Epsilon"))
})

test_that("texts are batched by length but returned in input order", {
  doubles <- local_entity_doubles()
  texts <- c("Longest text with Many Words", "Hi", "Medium Text")
  result <- get_entities(texts, c("d1", "d2", "d3"), doubles$tagger,
                         batch_size = 2, show.text_id = TRUE)
  expect_identical(doubles$trace$predict_calls[[1L]]$texts, c("Hi", "Medium Text"))
  expect_identical(unique(result$doc_id), c("d1", "d2", "d3"))
  expect_identical(result$entity, c("Longest", "Many", "Words", "Hi", "Medium", "Text"))
  expect_identical(result$text_id, rep(texts, c(3L, 1L, 2L)))
})

test_that("missing texts give NA rows and missing doc_ids are still processed", {
  doubles <- local_entity_doubles()
  result <- get_entities(c("Berlin calling", NA, ""), c(NA, "d2", "d3"), doubles$tagger)
  expect_identical(result$doc_id, c(NA, "d2", "d3"))
  expect_identical(result$entity, c("Berlin", NA, NA))
  expect_type(result$score, "double")
  expect_false("text_id" %in% names(result))
  # Only the non-missing texts reach the tagger.
  expect_setequal(unlist(lapply(doubles$trace$predict_calls, `[[`, "texts")),
                  c("Berlin calling", ""))
})

test_that("a failing text in a batch warns with its position and doc_id only", {
  doubles <- local_entity_doubles(fail_text = "Bad text")
  expect_warning(
    result <- get_entities(c("Good One", "Bad text", "Fine Two"), c("d1", "d2", "d3"),
                           doubles$tagger, batch_size = 3),
    "Error processing text 2 \\(doc_id: d2\\): synthetic prediction failure"
  )
  expect_identical(result$doc_id, c("d1", "d1", "d2", "d3", "d3"))
  expect_identical(result$entity, c("Good", "One", NA, "Fine", "Two"))
  # One failed batch call, then one call per text.
  expect_identical(lengths(lapply(doubles$trace$predict_calls, `[[`, "texts")),
                   c(3L, 1L, 1L, 1L))
})

test_that("entities are read from the tagger's label type, with 'ner' as fallback", {
  doubles <- local_entity_doubles(label_type = "ner-onto")
  get_entities("Paris is nice", "d1", doubles$tagger)
  expect_identical(unique(doubles$trace$label_types), "ner-onto")

  doubles <- local_entity_doubles()
  get_entities("Paris is nice", "d1", doubles$tagger)
  expect_identical(unique(doubles$trace$label_types), "ner")
})

test_that("progress and garbage collection messages appear only when verbose", {
  doubles <- local_entity_doubles()
  expect_silent(get_entities("Paris", "d1", doubles$tagger, gc.active = TRUE))
  messages <- capture_messages(capture_output(
    get_entities("Paris", "d1", doubles$tagger, gc.active = TRUE, verbose = TRUE)
  ))
  expect_match(messages, "Garbage collection after batch 1/1", fixed = TRUE, all = FALSE)
  expect_match(messages, "Total entities found", fixed = TRUE, all = FALSE)
})

# With a pretrained model ----------------------------------------------------------

test_that("get_entities finds entities with the standard NER model", {
  tagger <- flair_test_model("ner", "ner")
  texts <- c("John Smith works at Google in New York.",
             "The Eiffel Tower was built in 1889.")
  results <- get_entities(texts, c("doc1", "doc2"), tagger, batch_size = 2)

  expect_s3_class(results, "data.table")
  expect_identical(names(results), c("doc_id", "entity", "tag", "score"))
  expect_true(all(c("John Smith", "Google", "New York") %in% results$entity))
  expect_true(all(results$tag[!is.na(results$tag)] %in% c("PER", "ORG", "LOC", "MISC")))
  expect_true(all(results$doc_id %in% c("doc1", "doc2")))
  scores <- results$score[!is.na(results$score)]
  expect_true(all(scores > 0 & scores <= 1))
})

test_that("batch size does not change the entities found", {
  tagger <- flair_test_model("ner", "ner")
  texts <- c("Angela Merkel visited Paris.", NA, "",
             "UCD is one of the best universities in Ireland.",
             "TCD is older than Oxford.", "Apple opened an office in Berlin.")
  doc_ids <- paste0("doc", seq_along(texts))
  one <- get_entities(texts, doc_ids, tagger, batch_size = 1, show.text_id = TRUE)
  five <- get_entities(texts, doc_ids, tagger, batch_size = 5, show.text_id = TRUE)
  columns <- c("doc_id", "entity", "tag", "text_id")
  expect_identical(as.data.frame(one)[columns], as.data.frame(five)[columns])
  expect_equal(one$score, five$score, tolerance = 1e-4)
  expect_identical(unique(one$doc_id), doc_ids)
  expect_true(is.na(one$entity[one$doc_id == "doc2"]))
})

test_that("show.text_id and doc_ids are kept with a real tagger", {
  tagger <- flair_test_model("ner", "ner")
  result <- get_entities("John lives in Berlin.", "doc1", tagger, show.text_id = TRUE)
  expect_true("text_id" %in% names(result))
  expect_identical(unique(result$text_id), "John lives in Berlin.")
  expect_identical(unique(result$doc_id), "doc1")
  result <- get_entities(rep("John lives in Berlin.", 3), 1:3, tagger, batch_size = 2)
  expect_identical(unique(result$doc_id), 1:3)
})
