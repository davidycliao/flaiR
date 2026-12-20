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

test_that("Transformer constructors pass further arguments on to Flair", {
  calls <- list()
  constructor <- function(...) {
    calls[[length(calls) + 1L]] <<- list(...)
    invisible(NULL)
  }
  local_mocked_bindings(
    import = function(...) list(
      TransformerWordEmbeddings = constructor,
      TransformerDocumentEmbeddings = constructor
    ),
    .package = "flaiR"
  )

  flair_embeddings.TransformerWordEmbeddings()
  flair_embeddings.TransformerWordEmbeddings("distilbert-base-uncased", layer_mean = FALSE)
  flair_embeddings.TransformerDocumentEmbeddings(cls_pooling = "mean", is_token_embedding = FALSE)

  six <- c("model", "layers", "subtoken_pooling", "fine_tune",
           "allow_long_sentences", "use_context")
  expect_identical(names(calls[[1L]]), six)
  expect_identical(names(calls[[2L]]), c(six, "layer_mean"))
  expect_identical(calls[[2L]]$model, "distilbert-base-uncased")
  expect_false(calls[[2L]]$layer_mean)
  expect_identical(names(calls[[3L]]), c(six, "cls_pooling", "is_token_embedding"))
  expect_identical(calls[[3L]]$cls_pooling, "mean")
})
