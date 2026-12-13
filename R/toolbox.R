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
#' \dontrun{
#' embeddings <- array(runif(10 * 5 * 3), c(10, 5, 3))
#' result <- embeddings_to_matrix(embeddings, strategy = "average")
#' }
embeddings_to_matrix <- function(embeddings, strategy = "average") {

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
#'
#' @examples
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
#'
#' @importFrom htmltools HTML
#' @importFrom stringr str_replace_all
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
        boundary <- !grepl("^[\\p{L}\\p{N}_]$", before, perl = TRUE) &
          !grepl("^[\\p{L}\\p{N}_]$", after, perl = TRUE)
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
#' @param entity A character vector of entities annotated by the model.
#' @param tag A character vector of tags corresponding to the annotated entities.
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
#'
#' \dontrun{
#'   sample_df <- data.frame(
#'     entity = c("Microsoft", "USA", "dollar", "Bill Gates"),
#'     tag = c("ORG", "LOC", "MISC", "PER"),
#'     stringsAsFactors = FALSE
#'   )
#'   mapping <- map_entities(sample_df)
#' }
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

  required_tags <- c("ORG", "LOC", "MISC", "PER")

  # Check if at least one required tag is present
  if (!any(required_tags %in% unique(tag_col))) {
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

  return(coloring_entities)
}
