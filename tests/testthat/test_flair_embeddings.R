test_that("StackedEmbeddings rejects non-list and empty input before using Python", {
  local_mocked_bindings(.flair_import = function(...) stop("Python must not be used"))
  expect_error(flair_embeddings.StackedEmbeddings("not_a_list"),
               "embeddings_list should be a list of Flair embeddings.", fixed = TRUE)
  expect_error(flair_embeddings.StackedEmbeddings(list()), "it is empty", fixed = TRUE)
})

test_that("flair_embeddings() exposes the embedding classes", {
  skip_if_no_flair()
  embeddings_module <- flair_embeddings()
  expect_s3_class(embeddings_module, "python.builtin.module")
  expect_true(all(c("TransformerWordEmbeddings", "TransformerDocumentEmbeddings",
                    "WordEmbeddings", "FlairEmbeddings", "StackedEmbeddings",
                    "DocumentPoolEmbeddings") %in%
                    reticulate::py_list_attributes(embeddings_module)))
})

test_that("StackedEmbeddings rejects R objects and Python objects that are not embeddings", {
  skip_if_no_flair()
  expect_error(flair_embeddings.StackedEmbeddings(list("glove")),
               "R object of class 'character'", fixed = TRUE)
  expect_error(flair_embeddings.StackedEmbeddings(list(flair_data.Sentence("x"))),
               "is not a recognized Flair token embedding", fixed = TRUE)
})

test_that("cached GloVe embeddings can be stacked, embedded and pooled", {
  skip_if_no_flair()
  skip_if_flair_model_unavailable(
    "glove", cached = flair_embeddings_cached(c("glove.gensim", "glove.gensim.vectors.npy"))
  )
  glove <- flair_embeddings.WordEmbeddings("glove")
  expect_s3_class(glove, "flair.embeddings.token.WordEmbeddings")
  expect_identical(as.integer(glove$embedding_length), 100L)

  stacked <- flair_embeddings.StackedEmbeddings(list(glove))
  sentence <- flair_data.Sentence("Berlin is nice .")
  stacked$embed(sentence)
  embeddings <- process_embeddings(sentence)
  expect_identical(dim(embeddings), c(4L, 100L))
  expect_identical(rownames(embeddings), c("Berlin", "is", "nice", "."))

  pool <- flair_embeddings()$DocumentPoolEmbeddings(list(glove))
  expect_error(flair_embeddings.StackedEmbeddings(list(pool)),
               "is a document-level embedding", fixed = TRUE)
})

test_that("cached Flair contextual embeddings can be loaded", {
  skip_if_no_flair()
  skip_if_flair_model_unavailable(
    "news-forward", cached = flair_embeddings_cached("news-forward-0.4.1.pt")
  )
  embedding <- flair_embeddings.FlairEmbeddings("news-forward")
  expect_s3_class(embedding, "flair.embeddings.token.FlairEmbeddings")
  expect_identical(as.integer(embedding$embedding_length), 2048L)
})
