#' @title Import flair.data Module
#'
#' @description
#' The `flair.data` module provides essential utilities for text data
#' processing and representation in the Flair library. This function
#' gives access to various classes and utilities in the `flair.data` module,
#' most notably:
#' \itemize{
#'  \item **BoundingBox(left, top, right, bottom)**: Bases: tuple (Python); list (R)
#'   \itemize{
#'      \item left - str. Alias for field number 0.
#'      \item top - int Alias for field number 1
#'      \item right - int Alias for field number 2
#'      \item bottom - int Alias for field number 3
#'   }
#'
#'   \item **Sentence(text, use_tokenizer=True, language_code=None,
#'   start_position=0)**:A Sentence is a list of tokens and is used to
#'   represent a sentence or text fragment. `Sentence` can be imported by
#'   `flair_data()$Sentence` via flaiR.
#'   \itemize{
#'      \item text `Union[str, List[str], List[Token]]` - The original string (sentence), or a pre-tokenized list of tokens.
#'      \item use_tokenizer `Union[bool, Tokenizer]` - Specify a custom tokenizer to split the text into tokens. The default is `flair.tokenization.SegTokTokenizer`. If `use_tokenizer` is set to `False`, `flair.tokenization.SpaceTokenizer` will be used instead. The tokenizer will be ignored if `text` refers to pre-tokenized tokens.
#'      \item language_code `Optional[str]` - Language of the sentence. If not provided, `langdetect` will be called when the `language_code` is accessed for the first time.
#'      \item start_position `int` - Start character offset of the sentence in the superordinate document.
#'   }
#'   \item **Span(tokens, tag=None, score=1.0)**: Bases: _PartOfSentence.
#'   A Span is a slice of a Sentence, consisting of a list of Tokens.
#'    `Span` can be imported by `flair_data()$Span`.
#'
#'   \item **Token(text, head_id=None, whitespace_after=1, start_position=0, sentence=None)**:
#'   This class represents one word in a tokenized sentence.
#'   Each token may have any number of tags. It may also point to its head in a
#'   dependency tree. `Token` can be imported by `flair_data()$Token` via flaiR.
#'
#'   \item **Corpus(train=None, dev=None, test=None, name='corpus', sample_missing_splits=True)**: Represents a collection of sentences,
#'   facilitating operations like splitting into train/test/development
#'    sets and applying transformations. It is particularly useful
#'    for training and evaluating models on custom datasets.
#'    `Corpus` can be imported by `flair_data()$Corpus` via flaiR.
#'
#'   \item **Dictionary**: Represents a mapping between items and indices.
#'   It is useful for converting text into machine-readable formats.
#' }
#'
#' @return A Python module (`flair.data`). To access the classes and utilities.
#'
#' @seealso [flair.data](https://flairnlp.github.io/flair/master/api/flair.data.html#)
#' @export
#'
#' @examples
#' \dontrun{
#' Sentence <- flair_data()$Sentence
#' Token <- flair_data()$Token
#' Corpus <- flair_data()$Corpus
#' }
#'
#' @importFrom reticulate import
#'
#' @references
#' Python reference:
#' \preformatted{
#' from flair.data import Sentence
#' }
flair_data <- function() {
  flair_data <- .flair_import("flair.data")
  return(flair_data)
}


#' @title Create a Flair Sentence
#'
#' @description Creates one Flair `Sentence` object from one text. A single
#' character string is tokenized by Flair's default tokenizer. A list of
#' character strings is passed to Flair as pre-tokenized text, so each element
#' becomes one token.
#'
#' @param sentence_text A single character string to be converted into a Flair
#' Sentence object, or a list of character strings holding the tokens of an
#' already tokenized sentence. A character vector with more than one element is
#' an error: use `lapply()` to create one Sentence per text.
#' @return A Flair Sentence object.
#'
#' @examples
#' \dontrun{
#' flair_data.Sentence("The quick brown fox jumps over the lazy dog.")
#'
#' # One Sentence per text
#' texts <- c("I love Berlin.", "Paris is nice.")
#' sentences <- lapply(texts, flair_data.Sentence)
#'
#' # Pre-tokenized input: pass the tokens as a list
#' flair_data.Sentence(list("I", "love", "Berlin", "."))
#' }
#'
#' @references
#' Python equivalent: \preformatted{ from flair.data import Sentence
#' sentence = Sentence("The quick brown fox jumps over the lazy dog.")
#' }
#'
#' @seealso [Flair's GitHub Repository about Sentence object.](https://flairnlp.github.io/docs/tutorial-basics/basic-types)
#'
#' @note Ensure the input string is in a language compatible with the intended
#' Flair model. The function is not vectorized: when processing multiple texts,
#' use purrr or the basic R function lapply to create one Sentence per text.
#'
#' @importFrom reticulate import
#'
#' @export
flair_data.Sentence <- function(sentence_text) {
  if (is.character(sentence_text) && length(sentence_text) != 1L) {
    stop(
      "sentence_text must be a single character string, but a character ",
      "vector of length ", length(sentence_text), " was supplied. ",
      "flair_data.Sentence() creates one Sentence: use ",
      "lapply(texts, flair_data.Sentence) to create one Sentence per text, ",
      "or pass a list of tokens, e.g. list(\"I\", \"love\", \"Berlin\"), ",
      "for pre-tokenized text.",
      call. = FALSE
    )
  }
  flair_data <- .flair_import('flair.data')
  sentence <- flair_data$Sentence(sentence_text)
  return(sentence)
}
