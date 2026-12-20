#' @title Convert Embeddings to Matrix
#'
#' @description This function takes a three-dimensional array of embeddings and converts them to a two-dimensional matrix
#' based on the specified strategy.
#'
#' @param embeddings A three-dimensional array of shape (number_of_texts, number_of_words, embedding_dimension).
#' @param strategy A character string specifying the strategy to use. Options are "average", "concatenate",
#' "max_pooling", and "min_pooling".
#'
#' @return A two-dimensional matrix with the transformed embeddings.
#' @export
#' @examples
#' embeddings <- array(runif(10 * 5 * 3), c(10, 5, 3))
#' result <- embeddings_to_matrix(embeddings, strategy = "average")
#' dim(result)
embeddings_to_matrix <- function(embeddings, strategy = "average") {
  strategies <- c("average", "concatenate", "max_pooling", "min_pooling")
  if (!is.character(strategy) || length(strategy) != 1L || is.na(strategy) ||
      !strategy %in% strategies) {
    stop("Invalid strategy chosen. Use one of: ",
         paste(strategies, collapse = ", "), ".")
  }
  if (!is.numeric(embeddings) || length(dim(embeddings)) != 3L) {
    stop("'embeddings' must be a numeric three-dimensional array of shape ",
         "(number_of_texts, number_of_words, embedding_dimension).")
  }

  average_embedding <- function(embeddings) {
    apply(embeddings, c(1, 3), mean)
  }

  concatenate_embedding <- function(embeddings) {
    embedding_dim <- dim(embeddings)[3]
    do.call(rbind, lapply(1:dim(embeddings)[1], function(i) {
      as.vector(t(embeddings[i,,1:embedding_dim]))
    }))
  }

  max_pooling <- function(embeddings) {
    apply(embeddings, c(1, 3), max)
  }

  min_pooling <- function(embeddings) {
    apply(embeddings, c(1, 3), min)
  }

  switch(strategy,
         "average" = return(average_embedding(embeddings)),
         "concatenate" = return(concatenate_embedding(embeddings)),
         "max_pooling" = return(max_pooling(embeddings)),
         "min_pooling" = return(min_pooling(embeddings)),
         stop("Invalid strategy chosen.")
  )
}

#' @title Highlight Entities with Specified Colors and Tag
#'
#' @description This function highlights specified entities in a text string
#' with specified background colors, font colors, and optional labels.
#' Additionally, it allows setting a specific font type for highlighted text.
#'
#' @param text A character string containing the text to highlight.
#' @param entities_mapping A named list of lists, with each sub-list containing:
#'   \itemize{
#'     \item `words`: A character vector of words to highlight.
#'     \item `background_color`: A character string specifying the CSS color for the highlight background.
#'     \item `font_color`: A character string specifying the CSS color for the highlighted text.
#'     \item `label`: A character string specifying a label to append after each highlighted word.
#'     \item `label_color`: A character string specifying the CSS color for the label text.
#'   }
#' @param font_family A character string specifying the CSS font family for
#' the highlighted text and label. Default is "Arial".
#'
#' @return An HTML object containing the text with highlighted entities.
#' @details Text, entity names and labels are treated as plain text and escaped
#'   for HTML. Entity names are matched literally; longer names at the same
#'   position take precedence. Overlapping matches are highlighted only once.
#'   When the same name appears in several categories, the first category in
#'   `entities_mapping` is used.
#'
#'   A match counts only as a whole word: it is skipped when a letter, digit
#'   or underscore directly precedes or follows it (so "May" is not
#'   highlighted inside "Mayor"). This rule is not applied next to characters
#'   of scripts that do not separate words with spaces (Chinese, Japanese,
#'   Korean Hangul, Thai, Lao, Khmer and Myanmar), so entities in such text
#'   are highlighted.
#'
#'   Every occurrence of a listed name is highlighted, in every element of
#'   `text`. The mapping does not record which document or position the model
#'   tagged, so a name tagged once is highlighted wherever it appears, and a
#'   mapping built from many documents with [map_entities()] highlights
#'   entities from all of them. To highlight only what the model found in one
#'   document, build the mapping from that document's rows (for example
#'   `map_entities(results[results$doc_id == "doc1", ])`).
#'
#' @examples
#' # Runs without Python: a hand-made entity table
#' entities <- data.frame(
#'   entity = c("Bill Gates", "Microsoft", "Seattle"),
#'   tag = c("PER", "ORG", "LOC"),
#'   stringsAsFactors = FALSE
#' )
#' text <- "Bill Gates founded Microsoft, which is based near Seattle."
#' highlighted_text <- highlight_text(text, map_entities(entities))
#' print(highlighted_text)
#'
#' \dontrun{
#' # With a Flair model (downloads the 'ner' model on first use)
#' library(flaiR)
#' data("uk_immigration")
#' uk_immigration <- head(uk_immigration, 1)
#' tagger_ner <- load_tagger_ner("ner")
#' results <- get_entities(uk_immigration$text,
#'                         uk_immigration$speaker,
#'                         tagger_ner,
#'                         show.text_id = FALSE)
#'
#' highlighted_text <- highlight_text(uk_immigration$text, map_entities(results))
#' print(highlighted_text)
#' }
#'
#' @importFrom htmltools HTML
#' @export
highlight_text <- function(text, entities_mapping, font_family = "Arial") {
  fields <- c("words", "background_color", "font_color", "label", "label_color")
  scalar_text <- function(x) {
    is.character(x) && length(x) == 1L && !is.na(x)
  }
  valid_mapping <- function(x) {
    is.list(x) && all(fields %in% names(x)) &&
      is.character(x$words) && !anyNA(x$words) &&
      all(vapply(x[fields[-1L]], scalar_text, logical(1)))
  }
  if (!is.list(entities_mapping) ||
      !all(vapply(entities_mapping, valid_mapping, logical(1)))) {
    stop("'entities_mapping' must be a list with specific structure.")
  }
  if (!is.character(text) || anyNA(text)) {
    stop("'text' must be a character vector without missing values.")
  }
  if (!scalar_text(font_family) || !nzchar(font_family)) {
    stop("'font_family' must be a single character string.")
  }
  # Limit these values to CSS colors and font names, then escape the complete
  # attribute as well. CSS declarations, URLs and HTML attributes are not input.
  if (!grepl("^[[:alnum:] .,'\"_-]+$", font_family)) {
    stop("'font_family' must contain only CSS font names and separators.")
  }
  for (mapping in entities_mapping) {
    colors <- unlist(mapping[c("background_color", "font_color", "label_color")],
                     use.names = FALSE)
    if (any(!nzchar(colors)) ||
        any(!grepl("^[#[:alnum:](),.% /+_-]+$", colors)) ||
        any(grepl("(url|expression)[[:space:]]*\\(", colors,
                  ignore.case = TRUE))) {
      stop("Entity colors must be CSS color values without declarations or URLs.")
    }
  }
  escape <- htmltools::htmlEscape
  styles <- lapply(entities_mapping, function(mapping) {
    list(
      entity = escape(sprintf("background-color: %s; color: %s; font-family: %s",
                              mapping$background_color, mapping$font_color,
                              font_family), attribute = TRUE),
      label = escape(sprintf("color: %s; font-family: %s", mapping$label_color,
                             font_family), attribute = TRUE)
    )
  })
  wrapper_style <- escape(paste0("text-align: justify; font-family: ", font_family),
                          attribute = TRUE)

  is_word_char <- function(x) grepl("^[\\p{L}\\p{N}_]$", x, perl = TRUE)
  # Scripts that do not put spaces between words
  is_unspaced <- function(x) {
    grepl("^[\\p{Han}\\p{Hiragana}\\p{Katakana}\\p{Hangul}\\p{Thai}\\p{Lao}\\p{Khmer}\\p{Myanmar}]$",
          x, perl = TRUE)
  }

  render <- function(value) {
    starts <- widths <- categories <- integer()
    for (category in seq_along(entities_mapping)) {
      for (word in unique(entities_mapping[[category]]$words)) {
        if (!nzchar(word)) next
        positions <- gregexpr(word, value, fixed = TRUE)[[1L]]
        lengths <- attr(positions, "match.length")
        found <- positions > 0L
        positions <- positions[found]
        lengths <- lengths[found]
        if (!length(positions)) next
        before <- substring(value, pmax(1L, positions - 1L), positions - 1L)
        after <- substring(value, positions + lengths, positions + lengths)
        first <- substring(value, positions, positions)
        last <- substring(value, positions + lengths - 1L, positions + lengths - 1L)
        # Whole words only, except next to scripts written without spaces.
        boundary <- (!is_word_char(before) | is_unspaced(before) | is_unspaced(first)) &
          (!is_word_char(after) | is_unspaced(after) | is_unspaced(last))
        starts <- c(starts, positions[boundary])
        widths <- c(widths, lengths[boundary])
        categories <- c(categories, rep.int(category, sum(boundary)))
      }
    }

    # Match the original text once. Generated markup never becomes input to
    # another replacement, including when an entity is named "span" or "Arial".
    pieces <- character()
    cursor <- 1L
    for (index in order(starts, -widths)) {
      start <- starts[[index]]
      if (start < cursor) next
      end <- start + widths[[index]] - 1L
      category <- categories[[index]]
      pieces <- c(pieces, escape(substr(value, cursor, start - 1L)),
                  sprintf('<span style="%s">%s</span> <span style="%s">(%s)</span>',
                          styles[[category]]$entity,
                          escape(substr(value, start, end)),
                          styles[[category]]$label,
                          escape(entities_mapping[[category]]$label)))
      cursor <- end + 1L
    }
    pieces <- c(pieces, escape(substr(value, cursor, nchar(value))))
    sprintf('<div style="%s">%s</div>', wrapper_style, paste0(pieces, collapse = ""))
  }

  HTML(vapply(text, render, character(1), USE.NAMES = FALSE))
}


#' @title Create Mapping for NER Highlighting
#'
#' @description This function generates a mapping list for Named Entity Recognition (NER)
#' highlighting. The mapping list defines how different entity types should be
#' highlighted in text displays, defining the background color, font color, label, and label color
#' for each entity type.
#'
#' @param df A data frame containing at least two columns:
#'   \itemize{
#'     \item `entity`: A character vector of words/entities to be highlighted.
#'     \item `tag`: A character vector indicating the entity type of each word/entity.
#'   }
#' @param entity The name of the column of `df` that holds the entities
#' annotated by the model. Default is "entity".
#' @param tag The name of the column of `df` that holds the tags of the
#' annotated entities. Default is "tag".
#'
#' @details The result always contains the four CoNLL-03 categories (`ORG`,
#' `LOC`, `MISC`, `PER`) produced by models such as "ner", in that order.
#' Any other tag found in `df` is added after them with its own colors: the
#' OntoNotes tags of models such as "ner-ontonotes" (`PERSON`, `NORP`, `FAC`,
#' `GPE`, `PRODUCT`, `EVENT`, `WORK_OF_ART`, `LAW`, `LANGUAGE`, `DATE`,
#' `TIME`, `PERCENT`, `MONEY`, `QUANTITY`, `ORDINAL`, `CARDINAL`) each have a
#' default color, and other tags (for example from custom models) are shown
#' in gray. Rows with a missing entity or tag are ignored.
#'
#' The mapping pools entity names from all rows of `df`, across documents,
#' and keeps no document or position information. [highlight_text()] then
#' highlights every occurrence of these names in any text. If one name has
#' several tags in `df`, it is listed under each, and highlight_text() uses
#' the first category. To highlight one document's entities, pass only that
#' document's rows.
#'
#' @return A list with mapping settings for each entity type, where each entity type
#' is represented as a list containing:
#'   \itemize{
#'     \item `words`: A character vector of words to be highlighted.
#'     \item `background_color`: A character string representing the background color for highlighting the words.
#'     \item `font_color`: A character string representing the font color for the words.
#'     \item `label`: A character string to label the entity type.
#'     \item `label_color`: A character string representing the font color for the label.
#'   }
#'
#' @examples
#' sample_df <- data.frame(
#'   entity = c("Microsoft", "USA", "dollar", "Bill Gates"),
#'   tag = c("ORG", "LOC", "MISC", "PER"),
#'   stringsAsFactors = FALSE
#' )
#' mapping <- map_entities(sample_df)
#'
#' # OntoNotes tags
#' onto_df <- data.frame(
#'   entity = c("Barack Obama", "Paris", "Monday"),
#'   tag = c("PERSON", "GPE", "DATE"),
#'   stringsAsFactors = FALSE
#' )
#' names(map_entities(onto_df))
#'
#' @export
map_entities <- function(df, entity = "entity", tag = "tag") {
  ## Create Mapping for NER Highlighting
  ## Args:
  ##    df: A data frame containing at least two columns
  ##    entity: A character vector of entities annotated by the model.
  ##    tag: A character vector indicating the entity type of each word/entity.
  ##
  ## Returns:
  ##    list:  A list with mapping settings for each entity type.
  ##
  # Ensure 'entity' and 'tag' are valid column names in df
  if (!(entity %in% names(df)) || !(tag %in% names(df))) {
    stop("The specified entity or tag column names are not found in the data frame.")
  }

  entity_col <- df[[entity]]
  tag_col <- df[[tag]]

  # Ensure 'entity' and 'tag' are character vectors
  if (!is.character(entity_col) || !is.character(tag_col)) {
    stop("Entity and tag columns should be of type character.")
  }

  # Missing-result rows from get_entities() have no entity or tag. Exclude
  # these before logical indexing so they do not add NA to every category.
  complete <- !is.na(entity_col) & !is.na(tag_col)
  entity_col <- entity_col[complete]
  tag_col <- tag_col[complete]

  # Check if at least one named entity tag is present
  if (!length(tag_col) || !any(nzchar(tag_col))) {
    stop("The data frame must contain at least one named entity tag.")
  }

  coloring_entities <- list(
    ORG = list(words = unique(entity_col[tag_col == "ORG"]),
               background_color = "pink", font_color = "black",
               label = "ORG", label_color = "pink"),
    LOC = list(words = unique(entity_col[tag_col == "LOC"]),
               background_color = "lightblue", font_color = "black",
               label = "LOC", label_color = "blue"),
    MISC = list(words = unique(entity_col[tag_col == "MISC"]),
                background_color = "yellow", font_color = "black",
                label = "MISC", label_color = "orange"),
    PER = list(words = unique(entity_col[tag_col == "PER"]),
               background_color = "lightgreen", font_color = "black",
               label = "PER", label_color = "green")
  )

  # OntoNotes tags (ORG and LOC are shared with CoNLL-03 above):
  # background color and label color.
  ontonotes_colors <- list(
    PERSON = c("lightgreen", "green"),
    NORP = c("plum", "purple"),
    FAC = c("wheat", "saddlebrown"),
    GPE = c("paleturquoise", "teal"),
    PRODUCT = c("khaki", "olive"),
    EVENT = c("lightsalmon", "orangered"),
    WORK_OF_ART = c("lavender", "slateblue"),
    LAW = c("peachpuff", "chocolate"),
    LANGUAGE = c("lightcyan", "darkcyan"),
    DATE = c("lemonchiffon", "darkgoldenrod"),
    TIME = c("moccasin", "darkorange"),
    PERCENT = c("honeydew", "seagreen"),
    MONEY = c("palegreen", "darkgreen"),
    QUANTITY = c("mistyrose", "brown"),
    ORDINAL = c("aliceblue", "royalblue"),
    CARDINAL = c("lavenderblush", "mediumvioletred")
  )

  # Add the other tags present in the data: OntoNotes tags in their usual
  # order, then any remaining tags in order of appearance.
  other_tags <- setdiff(unique(tag_col[nzchar(tag_col)]), names(coloring_entities))
  other_tags <- c(intersect(names(ontonotes_colors), other_tags),
                  setdiff(other_tags, names(ontonotes_colors)))
  for (other_tag in other_tags) {
    colors <- ontonotes_colors[[other_tag]]
    if (is.null(colors)) colors <- c("gainsboro", "dimgray")
    coloring_entities[[other_tag]] <- list(
      words = unique(entity_col[tag_col == other_tag]),
      background_color = colors[[1]], font_color = "black",
      label = other_tag, label_color = colors[[2]]
    )
  }

  return(coloring_entities)
}
