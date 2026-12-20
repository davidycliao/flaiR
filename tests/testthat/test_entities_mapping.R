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

test_that("map_entities adds OntoNotes and unknown tags after the CoNLL-03 tags", {
  results <- data.frame(entity = c("Taiwan", "1999", "Ann", "Acme", "zorp"),
                        tag = c("GPE", "DATE", "PERSON", "ORG", "NEWTYPE"))
  mapping <- map_entities(results)

  expect_identical(names(mapping),
                   c("ORG", "LOC", "MISC", "PER", "PERSON", "GPE", "DATE", "NEWTYPE"))
  expect_identical(mapping$PERSON$words, "Ann")
  expect_identical(mapping$GPE$words, "Taiwan")
  expect_identical(mapping$GPE$label, "GPE")
  expect_identical(mapping$DATE$background_color, "lemonchiffon")
  expect_identical(mapping$NEWTYPE$background_color, "gainsboro")
  expect_identical(mapping$NEWTYPE$label_color, "dimgray")
  expect_identical(mapping$LOC$words, character())

  highlighted <- as.character(highlight_text("Ann from Acme visited Taiwan in 1999.", mapping))
  for (word in c("Ann", "Acme", "Taiwan", "1999")) {
    expect_match(highlighted, paste0(">", word, "</span>"), fixed = TRUE)
  }
  expect_match(highlighted, "(GPE)", fixed = TRUE)
})

test_that("map_entities works without CoNLL-03 tags and with custom column names", {
  results <- data.frame(text = c("Ann", "Ann", "Bo"), type = c("PERSON", "PERSON", "PERSON"))
  mapping <- map_entities(results, entity = "text", tag = "type")
  expect_identical(mapping$PERSON$words, c("Ann", "Bo"))
  expect_identical(lengths(lapply(mapping[c("ORG", "LOC", "MISC", "PER")], `[[`, "words")),
                   c(ORG = 0L, LOC = 0L, MISC = 0L, PER = 0L))
  expect_error(map_entities(results), "column names are not found", fixed = TRUE)
})

test_that("map_entities needs at least one non-missing character tag", {
  expect_error(map_entities(data.frame(entity = NA_character_, tag = NA_character_)),
               "at least one named entity tag", fixed = TRUE)
  expect_error(map_entities(data.frame(entity = "Ann", tag = "")),
               "at least one named entity tag", fixed = TRUE)
  expect_error(map_entities(data.frame(entity = "Ann", tag = 1)),
               "should be of type character", fixed = TRUE)
})
