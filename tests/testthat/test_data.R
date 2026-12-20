# Bundled datasets ------------------------------------------------------------------

test_that("the bundled datasets have their documented shapes", {
  shapes <- list(
    uk_immigration = c(125L, 12L), de_immigration = c(190L, 15L),
    cc_muller = c(5858L, 7L), hatespeech_zh_tw = c(1000L, 2L),
    gs_score = c(3500L, 3L), statements = c(5L, 2L)
  )
  for (name in names(shapes)) {
    data <- getExportedValue("flaiR", name)
    expect_s3_class(data, "data.frame")
    expect_identical(dim(data), shapes[[name]], label = name)
    expect_false(any(startsWith(names(data), "\ufeff")), label = name)
  }
})

test_that("the tibbles carry no readr parsing or grouping attributes", {
  for (name in c("uk_immigration", "de_immigration", "cc_muller", "hatespeech_zh_tw")) {
    data <- getExportedValue("flaiR", name)
    expect_s3_class(data, "tbl_df")
    expect_null(attr(data, "spec"), label = name)
    expect_null(attr(data, "problems"), label = name)
    expect_null(attr(data, "groups"), label = name)
    expect_false(inherits(data, "grouped_df"), label = name)
  }
})

test_that("dataset columns have the documented types and values", {
  expect_type(flaiR::uk_immigration$chair, "logical")
  expect_type(flaiR::uk_immigration$terms, "double")

  expect_identical(as.vector(table(flaiR::hatespeech_zh_tw$label)), c(926L, 74L))

  sentence_id <- flaiR::cc_muller$sentence_id
  expect_identical(sum(is.na(sentence_id)), 2158L)
  expect_false(anyDuplicated(sentence_id[!is.na(sentence_id)]) > 0L)
})
