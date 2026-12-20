# embeddings_to_matrix() -----------------------------------------------------------

# Two texts, three words, two dimensions.
toolbox_embeddings <- function() {
  array(c(1, 4,   2, 5,   3, 9,     # dimension 1: [text, word]
          10, 40, 20, 50, 30, 90),  # dimension 2
        dim = c(2L, 3L, 2L))
}

test_that("embeddings_to_matrix summarises the words of each text", {
  embeddings <- toolbox_embeddings()
  expect_identical(embeddings_to_matrix(embeddings),
                   embeddings_to_matrix(embeddings, "average"))
  expect_equal(embeddings_to_matrix(embeddings, "average"),
               rbind(c(2, 20), c(6, 60)))
  expect_equal(embeddings_to_matrix(embeddings, "max_pooling"),
               rbind(c(3, 30), c(9, 90)))
  expect_equal(embeddings_to_matrix(embeddings, "min_pooling"),
               rbind(c(1, 10), c(4, 40)))
})

test_that("concatenate keeps every word vector in word order", {
  result <- embeddings_to_matrix(toolbox_embeddings(), "concatenate")
  expect_identical(dim(result), c(2L, 6L))
  expect_equal(result[1, ], c(1, 10, 2, 20, 3, 30))
  expect_equal(result[2, ], c(4, 40, 5, 50, 9, 90))
})

test_that("embeddings_to_matrix rejects unknown strategies and non-array input", {
  embeddings <- toolbox_embeddings()
  for (strategy in list("median", NA_character_, c("average", "concatenate"), 1)) {
    expect_error(embeddings_to_matrix(embeddings, strategy),
                 "Invalid strategy chosen. Use one of: average, concatenate, max_pooling, min_pooling.",
                 fixed = TRUE)
  }
  expect_error(embeddings_to_matrix(matrix(1:4, 2)), "three-dimensional array", fixed = TRUE)
  expect_error(embeddings_to_matrix(array(letters[1:8], c(2, 2, 2))),
               "numeric three-dimensional array", fixed = TRUE)
  expect_error(embeddings_to_matrix(1:8), "three-dimensional array", fixed = TRUE)
})
