mock_device_tensor <- function(values, trace = new.env(parent = emptyenv())) {
  trace$calls <- character()
  record <- function(method) trace$calls <- c(trace$calls, method)
  host_tensor <- list(numpy = function() {
    record("numpy")
    values
  })
  detached_tensor <- list(cpu = function() {
    record("cpu")
    host_tensor
  })
  list(
    detach = function() {
      record("detach")
      detached_tensor
    },
    numpy = function() stop("Detach the tensor and move it to CPU first")
  )
}

test_that("process_embeddings detaches device tensors before converting to NumPy", {
  second_trace <- new.env(parent = emptyenv())
  sentence <- list(tokens = list(
    list(text = "hello", embedding = mock_device_tensor(c(1, 2))),
    list(text = "world", embedding = mock_device_tensor(c(3, 4), second_trace))
  ))

  expect_identical(process_embeddings(sentence),
                   rbind(hello = c(1, 2), world = c(3, 4)))
  expect_identical(second_trace$calls, c("detach", "cpu", "numpy"))
})

test_that("embedding validity uses the same device conversion and rejects empty values", {
  expect_true(.has_valid_embeddings(list(tokens = list(
    list(embedding = mock_device_tensor(c(1, 2)))
  ))))
  expect_false(.has_valid_embeddings(list(tokens = list(
    list(embedding = mock_device_tensor(numeric()))
  ))))
})

test_that("device conversion preserves existing embedding and text errors", {
  expect_error(process_embeddings(NULL), "Invalid input: sentence or tokens is NULL")
  expect_error(process_embeddings(list(tokens = list())), "Sentence needs to be embedded")
  expect_error(process_embeddings(list(tokens = list(
    list(text = "hello", embedding = mock_device_tensor(c(1, 2))),
    list(text = "world", embedding = mock_device_tensor(NULL))
  ))), "No embedding found for token at position 2")
  expect_error(process_embeddings(list(tokens = list(
    list(embedding = mock_device_tensor(c(1, 2)))
  ))), "Token text is missing")
})
