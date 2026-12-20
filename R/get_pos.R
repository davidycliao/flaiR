#' @title Tagging Part-of-Speech Tagging with Flair Models
#'
#' @description This function returns a data table of POS tags and other related
#'  data for the given texts.
#'
#' @param texts A character vector containing texts to be processed.
#' @param doc_ids A character vector containing document ids.
#' @param tagger A tagger object (default is NULL), for example from
#' [load_tagger_pos()]. Load it once and pass it in when you call `get_pos()`
#' repeatedly.
#' @param language The name of the Flair POS model to load when `tagger` is
#' NULL, for example "pos", "pos-fast", "upos", "upos-fast" or "de-pos". It is
#' passed to [load_tagger_pos()], so it must be a Flair model name, not a
#' language code such as "en". If NULL (the default), "pos-fast" is used.
#' Ignored, with a warning, when `tagger` is supplied.
#' @param show.text_id A logical value. If TRUE, includes the actual text from
#' which the entity was extracted in the resulting data table. Useful for
#' verification and traceability purposes but might increase the size of
#' the output. Default is FALSE.
#' @param gc.active A logical value. If TRUE, runs the garbage collector after
#' processing all texts. This can help in freeing up memory by releasing unused
#' memory space, especially when processing a large number of texts.
#' Default is FALSE.
#' @return A data.table containing the following columns:
#' \describe{
#'   \item{`doc_id`}{The document identifier corresponding to each text.}
#'   \item{`token_id`}{The position of the token in the tokenized text,
#'   counted from 0: the first token of each text has `token_id` 0.}
#'   \item{`text_id`}{The actual text input, or NA when `show.text_id = FALSE`.}
#'   \item{`token`}{The individual word or token from the text that was
#'   POS tagged.}
#'   \item{`tag`}{The part-of-speech tag assigned to the token by
#'   the Flair library.}
#'   \item{`score`}{A confidence score (numeric) for the
#'   assigned POS tag, at full precision.}
#' }
#' Texts that are NA, empty or yield no tags give one row in which
#' `token_id`, `token`, `tag` and `score` are NA; these columns keep the same
#' types as in other rows. Texts whose `doc_id` is NA are still tagged.
#'
#' @import reticulate
#' @export
#'
#' @examples
#' \dontrun{
#' library(reticulate)
#' library(flaiR)
#' tagger_pos_fast <- load_tagger_pos('pos-fast')
#' texts <- c("UCD is one of the best universities in Ireland.",
#'            "Essex is not in the Russell Group, but it is famous for political science research.",
#'            "TCD is the oldest university in Ireland.")
#' doc_ids <- c("doc1", "doc2", "doc3")
#'
#' get_pos(texts, doc_ids, tagger_pos_fast)
#' }
get_pos <- function(texts, doc_ids = NULL, tagger = NULL, language = NULL,
                    show.text_id = FALSE, gc.active = FALSE ) {
  # Check environment pre-requisites
  check_prerequisites()
  check_show.text_id(show.text_id)

  # Check and prepare texts and doc_ids
  texts_and_ids <- check_texts_and_ids(texts, doc_ids)
  texts <- texts_and_ids$texts
  doc_ids <- texts_and_ids$doc_ids

  # Import the `Sentence` tokenizer from Python's Flair
  Sentence <- flair_data()$Sentence

  # If tagger is null, `language` names the model; `load_tagger_pos` defaults to "pos-fast".
  if (is.null(tagger)) {
    tagger <- load_tagger_pos(language, show_tags = FALSE)
  } else if (!is.null(language)) {
    warning("Both 'tagger' and 'language' were supplied; 'language' is ignored ",
            "and the supplied tagger is used.", call. = FALSE)
  }

  # The annotation layer the tagger writes to (e.g. "pos" or "upos"). Without
  # one, all labels of the sentence are used.
  label_type <- .tagger_label_type(tagger, default = NA_character_)

  ## `process_text` Function:
  ##
  ## This function processes individual text samples to extract POS (Part of Speech) tags
  ## and other relevant information using the Flair NLP library. The function takes an
  ## index 'i' to process individual text samples from the provided lists.
  ##
  ## Process:
  ## 1. The function first checks if the text at the provided index is missing (NA).
  ##    If so, it returns a data.table with NA values for all columns.
  ## 2. If the text is valid, it tokenizes the text using the Flair's Sentence function
  ##    and predicts POS tags using the pre-loaded `tagger`.
  ## 3. If no POS tags are detected for the text, it again returns a data.table with
  ##    NA values, indicating the absence of detected tags.
  ## Token, tag and score are read from Flair's Label and Token objects.
  ## `token_id` is the 0-based token position (Flair's Token.idx - 1).
  process_text <- function(i) {
    text <- texts[[i]]
    text_id <- if (isTRUE(show.text_id)) as.character(text) else NA_character_
    empty_row <- function() {
      data.table(doc_id = doc_ids[[i]],
                 token_id = NA_real_,
                 text_id = text_id,
                 token = NA_character_,
                 tag = NA_character_,
                 score = NA_real_)
    }
    if (is.na(text)) {
      return(empty_row())
    }
    sentence <- Sentence(text)
    tagger$predict(sentence)
    tag_list <- if (is.na(label_type)) {
      sentence$labels
    } else {
      sentence$get_labels(label_type)
    }

    # Check if there are no pos tag in tag_list if tag_list empty returns NAs
    if (length(tag_list) == 0) {
      return(empty_row())
    } else {
      tokens <- lapply(tag_list, function(x) x$data_point)
      if (!all(vapply(tokens, inherits, logical(1), what = "flair.data.Token"))) {
        stop("get_pos() needs a tagger that labels single tokens, such as a ",
             "part-of-speech model from load_tagger_pos(). This tagger labels ",
             "spans; use get_entities() for named entity taggers.", call. = FALSE)
      }
      return(data.table(
        doc_id = rep(doc_ids[[i]], length(tag_list)),
        token_id = vapply(tokens, function(x) as.numeric(x$idx) - 1, numeric(1)),
        text_id = text_id,
        token = vapply(tokens, function(x) x$text, character(1)),
        tag = vapply(tag_list, function(x) x$value, character(1)),
        score = vapply(tag_list, function(x) x$score, numeric(1))
      ))
    }
  }

  results_list <- lapply(seq_along(texts), process_text)
  results_dt <- rbindlist(results_list, fill=TRUE)

  # Activate garbage collection
  check_and_gc(gc.active)

  return(results_dt)
}
