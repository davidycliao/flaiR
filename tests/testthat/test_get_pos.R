# Test doubles -------------------------------------------------------------------
# A fake Sentence whose tagger labels every whitespace token with "TAG".

fake_token <- function(text, idx, class = "flair.data.Token") {
  structure(list(text = text, idx = idx), class = class)
}

local_pos_doubles <- function(label_type = NULL, data_point_class = "flair.data.Token",
                              score = 0.123456789, .env = parent.frame()) {
  trace <- new.env(parent = emptyenv())
  trace$label_types <- character()
  make_sentence <- function(text) {
    sentence <- new.env(parent = emptyenv())
    sentence$labels <- list()
    sentence$tag <- function() {
      words <- strsplit(text, " ", fixed = TRUE)[[1L]]
      words <- words[nzchar(words)]
      sentence$labels <- lapply(seq_along(words), function(i) {
        list(value = "TAG", score = score,
             data_point = fake_token(words[[i]], i, data_point_class))
      })
    }
    sentence$get_labels <- function(type) {
      trace$label_types <- c(trace$label_types, type)
      sentence$labels
    }
    sentence
  }
  local_mocked_bindings(
    check_prerequisites = function(...) TRUE,
    flair_data = function(...) list(Sentence = make_sentence),
    load_tagger_pos = function(...) stop("No model should be loaded"),
    .package = "flaiR", .env = .env
  )
  tagger <- list(predict = function(sentence) sentence$tag(), label_type = label_type)
  list(tagger = tagger, trace = trace)
}

# Without Python -------------------------------------------------------------------

test_that("get_pos validates texts and doc_ids before tagging", {
  doubles <- local_pos_doubles()
  expect_error(get_pos("TCD in less better than Oxford", c("doc1", "doc2"),
                       tagger = doubles$tagger),
               "The lengths of texts and doc_ids do not match.")
  expect_error(get_pos(character(0), tagger = doubles$tagger),
               "The texts cannot be NULL or empty.")
  expect_error(get_pos("text", "doc1", tagger = doubles$tagger, show.text_id = NA),
               "should be a non-NA logical value")
})

test_that("get_pos returns 0-based token ids, full-precision scores and typed NA rows", {
  doubles <- local_pos_doubles()
  result <- get_pos(c("Hello big world", NA, ""), c(NA, "d2", "d3"),
                    tagger = doubles$tagger, show.text_id = TRUE)
  expect_identical(names(result), c("doc_id", "token_id", "text_id", "token", "tag", "score"))
  expect_identical(result$doc_id, c(NA, NA, NA, "d2", "d3"))
  expect_identical(result$token_id, c(0, 1, 2, NA, NA))
  expect_identical(result$token, c("Hello", "big", "world", NA, NA))
  expect_identical(result$tag, c("TAG", "TAG", "TAG", NA, NA))
  expect_identical(result$score[1:3], rep(0.123456789, 3L))
  expect_identical(result$text_id, c(rep("Hello big world", 3L), NA, ""))
  expect_type(result$token_id, "double")
  expect_type(result$score, "double")
  expect_type(result$tag, "character")
  expect_type(result$text_id, "character")

  hidden <- get_pos("Hello", "d1", tagger = doubles$tagger)
  expect_identical(hidden$text_id, NA_character_)
})

test_that("get_pos reads the tagger's label type and warns when language is ignored", {
  doubles <- local_pos_doubles(label_type = "upos")
  get_pos("Hello world", "d1", tagger = doubles$tagger)
  expect_identical(unique(doubles$trace$label_types), "upos")
  expect_warning(get_pos("Hello", "d1", tagger = doubles$tagger, language = "pos"),
                 "'language' is ignored")
})

test_that("get_pos rejects taggers that label spans", {
  doubles <- local_pos_doubles(data_point_class = "flair.data.Span")
  expect_error(get_pos("Barack Obama", "d1", tagger = doubles$tagger),
               "needs a tagger that labels single tokens")
})

test_that("get_pos collects garbage after all texts when asked", {
  doubles <- local_pos_doubles()
  expect_message(get_pos(c("a b", "c"), 1:2, tagger = doubles$tagger, gc.active = TRUE),
                 "Garbage collection after processing all texts")
})

# With pretrained models -----------------------------------------------------------

ucd_texts <- c("UCD is one of the best universities in Ireland.",
               "Essex is famous in social science research",
               "TCD is the oldest one in Ireland.")

test_that("get_pos tags every token with a model loaded by name", {
  skip_if_no_flair()
  skip_if_flair_model_unavailable("upos-fast")
  result <- suppressMessages(get_pos(ucd_texts, c("doc1", "doc2", "doc3"),
                                     language = "upos-fast"))
  # 10 + 7 + 8 tokens from Flair's tokenizer, one tag each
  expect_equal(nrow(result), 25)
  expect_identical(names(result), c("doc_id", "token_id", "text_id", "token", "tag", "score"))
  expect_identical(as.integer(table(result$doc_id)), c(10L, 7L, 8L))
  expect_false(anyNA(result$tag))
  expect_identical(result$token_id[result$doc_id == "doc2"], as.numeric(0:6))
  expect_true(all(result$score > 0 & result$score <= 1))
})

test_that("get_pos uses a supplied tagger and its tag set", {
  tagger <- flair_test_model("pos-fast", "pos")
  result <- get_pos(ucd_texts, c("doc1", "doc2", "doc3"), tagger = tagger)
  expect_equal(nrow(result), 25)
  expect_true(all(result$tag %in% tagger$label_dictionary$get_items()))
  expect_identical(result$token[1:3], c("UCD", "is", "one"))
  expect_warning(get_pos("Hello", "d1", tagger = tagger, language = "upos-fast"),
                 "'language' is ignored")
})

test_that("missing and empty texts give typed NA rows with a real tagger", {
  tagger <- flair_test_model("pos-fast", "pos")
  result <- get_pos(c(NA, "", "NA"), c("a", "b", "c"), tagger = tagger,
                    show.text_id = TRUE, gc.active = FALSE)
  expect_identical(result$doc_id, c("a", "b", "c"))
  expect_identical(result$tag[1:2], c(NA_character_, NA_character_))
  # The string "NA" is a word, not a missing value.
  expect_false(is.na(result$tag[[3L]]))
  expect_true(result$tag[[3L]] %in% tagger$label_dictionary$get_items())
  expect_identical(result$text_id, c(NA, "", "NA"))
})

test_that("get_pos loads the default model when no tagger or language is given", {
  skip_if_no_flair()
  skip_if_flair_model_unavailable("pos-fast")
  messages <- capture_messages(result <- get_pos("Hello World", "doc1"))
  expect_match(messages, "Model name not specified. Using default 'pos-fast' model.",
               fixed = TRUE, all = FALSE)
  expect_match(messages, "Loading POS tagger model: pos-fast", fixed = TRUE, all = FALSE)
  # The tag dictionary is not printed.
  expect_false(any(grepl("POS Tagger Dictionary", messages, fixed = TRUE)))
  expect_identical(result$token, c("Hello", "World"))
})

test_that("a named entity tagger is rejected by get_pos", {
  tagger <- flair_test_model("ner", "ner")
  expect_error(get_pos("George Washington went to Washington.", "d1", tagger = tagger),
               "needs a tagger that labels single tokens")
})
