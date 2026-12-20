# Ensure highlight_text is correctly structured
test_that("highlight_text handles entities_mapping input correctly", {
  correct_structure <- list(
    list(
      words = "example",
      background_color = "blue",
      font_color = "white",
      label = "example label",
      label_color = "black"
    )
  )

  expect_silent(highlight_text("Some text", correct_structure))

  incorrect_structure <- list(
    list(
      words = c("example"),
      font_color = "white",
      label = "example label",
      label_color = "black"
    )
  )

  expect_error(highlight_text("Some text", incorrect_structure), "'entities_mapping' must be a list with specific structure.")
})

# Ensure font_family is a single character string
test_that("highlight_text handles font_family input correctly", {
  entities_mapping <- list(
    list(
      words = c("example"),
      background_color = "blue",
      font_color = "white",
      label = "example label",
      label_color = "black"
    )
  )

  expect_silent(highlight_text("Some text", entities_mapping, font_family = "Arial"))
  expect_error(highlight_text("Some text", entities_mapping, font_family = c("Arial", "Verdana")), "'font_family' must be a single character string.")
  expect_error(highlight_text("Some text", entities_mapping, font_family = 123), "'font_family' must be a single character string.")
})

# `highlight_text` correctly highlights and justifies text
test_that("highlight_text correctly highlights and justifies text", {
  # Creating a sample entity mapping
  entities_mapping <- list(
    ORG = list(words = c("Apple", "Google"),
               background_color = "yellow",
               font_color = "black",
               label = "ORG",
               label_color = "blue")
  )

  # Text to test
  test_text <- "Apple and Google are tech giants."

  # Running the function to get the output
  highlighted_text <- highlight_text(test_text, entities_mapping)

  # Convert HTML to character to perform checks
  highlighted_text_as_char <- as.character(highlighted_text)

  # Check 1: Test if the function adds the correct span tags around the specified words
  expect_true(grepl('<span style="background-color: yellow; color: black; font-family: Arial">Apple</span>', highlighted_text_as_char))
  expect_true(grepl('<span style="background-color: yellow; color: black; font-family: Arial">Google</span>', highlighted_text_as_char))

  # Check 2: Test if label and label colors are applied correctly
  expect_true(grepl('<span style="color: blue; font-family: Arial">\\(ORG\\)</span>', highlighted_text_as_char))

  # Check 3: Ensure that the returned text is justified and uses the correct font family
  expect_true(grepl('<div style="text-align: justify; font-family: Arial">', highlighted_text_as_char))

  # Check 4: Ensure that the input text and entity mapping do not change
  expect_equal(test_text, "Apple and Google are tech giants.")
  expect_equal(entities_mapping$ORG$words, c("Apple", "Google"))
})

highlight_mapping <- function(words, label = "ORG") {
  list(words = words, background_color = "yellow", font_color = "black",
       label = label, label_color = "blue")
}

test_that("highlight_text escapes source text, matched entities and labels", {
  mapping <- list(ORG = highlight_mapping(
    c("A&B", "<svg/onload=alert(1)>"),
    label = '</span><img src=x onerror=alert(1)>'
  ))
  result <- as.character(highlight_text(
    '<script>alert(1)</script> A&B <svg/onload=alert(1)>', mapping
  ))

  expect_false(grepl("<(script|img|svg)", result))
  expect_match(result, "&lt;script&gt;alert(1)&lt;/script&gt;", fixed = TRUE)
  expect_match(result, ">A&amp;B</span>", fixed = TRUE)
  expect_match(result, "&lt;svg/onload=alert(1)&gt;</span>", fixed = TRUE)
  expect_match(result, "&lt;/span&gt;&lt;img src=x onerror=alert(1)&gt;", fixed = TRUE)
  expect_false(grepl("&amp;lt;", result, fixed = TRUE))
})

test_that("highlight_text matches punctuation literally without replacing other words", {
  mapping <- list(ORG = highlight_mapping(c("a.b", "C++", "[x]", "R&D")))
  result <- as.character(highlight_text("axb a.b C++ [x] R&D", mapping))

  expect_match(result, ">axb <span", fixed = TRUE)
  for (word in c("a.b", "C++", "[x]", "R&amp;D")) {
    expect_match(result, paste0(">", word, "</span>"), fixed = TRUE)
  }
  expect_equal(length(regmatches(result, gregexpr("<span ", result, fixed = TRUE))[[1L]]), 8L)
})

test_that("highlight_text never searches generated markup or labels", {
  mapping <- list(ORG = highlight_mapping(c("Apple", "span", "Arial", "color", "ORG")))
  result <- as.character(highlight_text("Apple span Arial color ORG", mapping))

  expect_equal(length(regmatches(result, gregexpr("<span ", result, fixed = TRUE))[[1L]]), 10L)
  expect_equal(length(regmatches(result, gregexpr("</span>", result, fixed = TRUE))[[1L]]), 10L)
  expect_equal(length(regmatches(result, gregexpr("(ORG)", result, fixed = TRUE))[[1L]]), 5L)
})

test_that("highlight_text resolves overlapping and repeated entities once", {
  mapping <- list(
    ORG = highlight_mapping(c("New York", "New York City", "York", "New York")),
    LOC = highlight_mapping("New York City", label = "LOC")
  )
  result <- as.character(highlight_text("New York City and New York.", mapping))

  expect_match(result, ">New York City</span>", fixed = TRUE)
  expect_match(result, ">New York</span>", fixed = TRUE)
  expect_false(grepl(">York</span>", result, fixed = TRUE))
  expect_false(grepl("(LOC)", result, fixed = TRUE))
  expect_equal(length(regmatches(result, gregexpr("<span ", result, fixed = TRUE))[[1L]]), 4L)
})

test_that("highlight_text supports empty and unnamed mappings", {
  expect_identical(as.character(highlight_text("<x> & y", list())),
                   '<div style="text-align: justify; font-family: Arial">&lt;x&gt; &amp; y</div>')
  expect_match(as.character(highlight_text("Apple", list(highlight_mapping("Apple")))),
               ">Apple</span>", fixed = TRUE)
  expect_identical(as.character(highlight_text("", list())),
                   '<div style="text-align: justify; font-family: Arial"></div>')
})

test_that("highlight_text validates every mapping and prevents style injection", {
  mapping <- list(ORG = highlight_mapping("Apple"))
  invalid <- c(mapping, list(list(words = "Google")))
  expect_error(highlight_text("Apple", invalid), "specific structure", fixed = TRUE)
  invalid <- mapping
  invalid$ORG$words <- NA_character_
  expect_error(highlight_text("Apple", invalid), "specific structure", fixed = TRUE)
  invalid <- mapping
  invalid$ORG$background_color <- 'red; background-image: url(https://example.com)'
  expect_error(highlight_text("Apple", invalid), "CSS color", fixed = TRUE)
  invalid$ORG$background_color <- 'url(//example.com)'
  expect_error(highlight_text("Apple", invalid), "CSS color", fixed = TRUE)
  expect_error(highlight_text("Apple", mapping, font_family = 'Arial" onmouseover="alert(1)'),
               "CSS font names", fixed = TRUE)
  expect_error(highlight_text("Apple", mapping, font_family = NA_character_),
               "single character string", fixed = TRUE)
  expect_error(highlight_text(NA_character_, mapping), "without missing values", fixed = TRUE)
  result <- as.character(highlight_text("Apple", mapping,
                                         font_family = '"Noto Sans", sans-serif'))
  expect_match(result, "&quot;Noto Sans&quot;, sans-serif", fixed = TRUE)
})

test_that("highlight_text preserves Unicode text, word boundaries and vector input", {
  mapping <- list(ORG = highlight_mapping("café"))
  result <- as.character(highlight_text(c("café décafé", "un café"), mapping))

  expect_match(result, ">café</span>", fixed = TRUE)
  expect_match(result, "décafé</div>", fixed = TRUE)
  expect_equal(length(regmatches(result, gregexpr("<span ", result, fixed = TRUE))[[1L]]), 4L)
  expect_equal(length(regmatches(result, gregexpr("<div ", result, fixed = TRUE))[[1L]]), 2L)
})


count_spans <- function(result) {
  length(regmatches(result, gregexpr("<span ", result, fixed = TRUE))[[1L]])
}

test_that("highlight_text highlights entities in text written without spaces", {
  mapping <- list(
    ORG = highlight_mapping("Google"),
    LOC = highlight_mapping(c("\u53f0\u7063", "\u53f0\u5317"), label = "LOC")
  )
  # "I live in Taiwan, Google is in Taipei."
  result <- as.character(highlight_text(
    "\u6211\u4f4f\u5728\u53f0\u7063\uff0cGoogle\u5728\u53f0\u5317\u3002", mapping
  ))
  expect_identical(count_spans(result), 6L)
  expect_match(result, ">Google</span>", fixed = TRUE)
  expect_match(result, ">\u53f0\u7063</span>", fixed = TRUE)
  expect_match(result, ">\u53f0\u5317</span>", fixed = TRUE)

  # Latin words next to Chinese characters are entities; parts of longer
  # Latin words are not.
  expect_identical(count_spans(as.character(highlight_text("\u5728Google\u5728", mapping))), 2L)
  expect_identical(count_spans(as.character(highlight_text("\u5728Googleplex\u5728", mapping))), 0L)
  expect_identical(count_spans(as.character(highlight_text("Googleplex", mapping))), 0L)
  date <- list(DATE = highlight_mapping("May", label = "DATE"))
  expect_identical(count_spans(as.character(highlight_text("The Mayor met in May.", date))), 2L)
})

test_that("highlight_text handles Japanese and Korean entities", {
  mapping <- list(LOC = highlight_mapping(c("\u6771\u4eac", "\uc11c\uc6b8"), label = "LOC"))
  # "I live in Tokyo." / "I live in Seoul."
  result <- as.character(highlight_text(c(
    "\u79c1\u306f\u6771\u4eac\u306b\u4f4f\u3093\u3067\u3044\u307e\u3059\u3002",
    "\uc800\ub294\uc11c\uc6b8\uc5d0\uc0b4\uc544\uc694."
  ), mapping))
  # HTML() joins the rendered texts into one string.
  expect_match(result, "\u306f<span [^>]*>\u6771\u4eac</span>")
  expect_match(result, "\ub294<span [^>]*>\uc11c\uc6b8</span>")
  expect_identical(count_spans(result), 4L)
  expect_identical(lengths(gregexpr("<div ", result, fixed = TRUE)), 2L)
})
