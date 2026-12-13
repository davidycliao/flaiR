# map_entities returns correct mapping

test_that("map_entities returns correct mapping", {
  # Creating a sample data frame
  sample_df <- data.frame(entity = c("Paris", "OpenAI", "John Doe", "Unknown"),
                          tag = c("LOC", "ORG", "PER", "MISC"),
                          stringsAsFactors = FALSE)

  # Running map_entities to get the entities mapping
  entities_mapping <- map_entities(sample_df)

  # Checking that the mapping contains correct words for each tag
  expect_equal(entities_mapping$ORG$words, "OpenAI")
  expect_equal(entities_mapping$LOC$words, "Paris")
  expect_equal(entities_mapping$PER$words, "John Doe")
  expect_equal(entities_mapping$MISC$words, "Unknown")

  # Checking that the mapping contains correct background color for each tag
  expect_equal(entities_mapping$ORG$background_color, "pink")
  expect_equal(entities_mapping$LOC$background_color, "lightblue")
  expect_equal(entities_mapping$PER$background_color, "lightgreen")
  expect_equal(entities_mapping$MISC$background_color, "yellow")
})

test_that("map_entities handles errors correctly", {
  # Creating a sample data frame without necessary columns
  incorrect_df <- data.frame(entity = c("Paris", "OpenAI", "John Doe", "Unknown"),
                             stringsAsFactors = FALSE)

  # Expecting an error when running map_entities with incorrect input
  expect_error(map_entities(incorrect_df), "The specified entity or tag column names are not found in the data frame.")
})

test_that("mixed entity and missing-result rows produce a usable highlight mapping", {
  results <- data.frame(entity = c("Apple", NA_character_, "Berlin"),
                        tag = c("ORG", NA_character_, "LOC"))
  mapping <- map_entities(results)

  expect_identical(mapping$ORG$words, "Apple")
  expect_identical(mapping$LOC$words, "Berlin")
  expect_identical(mapping$PER$words, character())
  expect_false(anyNA(unlist(lapply(mapping, `[[`, "words"))))
  highlighted <- as.character(highlight_text("Apple in Berlin", mapping))
  expect_match(highlighted, ">Apple</span>", fixed = TRUE)
  expect_match(highlighted, ">Berlin</span>", fixed = TRUE)
})
