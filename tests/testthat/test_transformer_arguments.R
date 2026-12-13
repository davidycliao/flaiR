test_that("Transformer constructors pass only supported Flair arguments", {
  calls <- list()
  constructor <- function(model, layers, subtoken_pooling, fine_tune,
                          allow_long_sentences, use_context) {
    arguments <- as.list(environment())
    calls[[length(calls) + 1L]] <<- arguments
    arguments
  }
  local_mocked_bindings(
    import = function(module, ...) {
      expect_identical(module, "flair.embeddings")
      list(
        TransformerWordEmbeddings = constructor,
        TransformerDocumentEmbeddings = constructor
      )
    },
    .package = "flaiR"
  )

  word <- flair_embeddings.TransformerWordEmbeddings()
  document <- flair_embeddings.TransformerDocumentEmbeddings(
    model = "custom-transformer", layers = "-1", fine_tune = TRUE,
    allow_long_sentences = FALSE, use_context = TRUE
  )

  expect_length(calls, 2L)
  expect_identical(word$model, "bert-base-uncased")
  expect_identical(document$model, "custom-transformer")
  expect_identical(document$layers, "-1")
  expect_true(document$fine_tune)
  expect_false(document$allow_long_sentences)
  expect_true(document$use_context)
  expect_false("memory_efficient" %in% names(word))
  expect_false("memory_efficient" %in% names(document))
})

test_that("the legacy memory argument does not reach the transformer model", {
  constructor <- function(model, layers, subtoken_pooling, fine_tune,
                          allow_long_sentences, use_context) {
    list(model = model)
  }
  local_mocked_bindings(
    import = function(...) list(
      TransformerWordEmbeddings = constructor,
      TransformerDocumentEmbeddings = constructor
    ),
    .package = "flaiR"
  )

  expect_warning(
    word <- flair_embeddings.TransformerWordEmbeddings(memory_efficient = TRUE),
    "memory_efficient"
  )
  expect_warning(
    document <- flair_embeddings.TransformerDocumentEmbeddings(memory_efficient = FALSE),
    "memory_efficient"
  )
  expect_identical(word$model, "bert-base-uncased")
  expect_identical(document$model, "bert-base-uncased")
})
