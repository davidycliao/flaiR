#' @title Initialization of Flair Embeddings Modules
#'
#' @description This function provides an interface for R users to access and utilize the
#' `flair.embeddings` module from the Flair NLP library. Flair's embedding functionalities offer
#' various state-of-the-art embeddings crucial for natural language processing tasks. By using this function,
#' R users can seamlessly incorporate these advanced embeddings into their NLP workflows without delving
#' deep into Python. Essentially, this function acts as a bridge between R's ecosystem and Flair's rich
#' embedding capabilities.
#'
#' @details This function allows R users to access the following Flair embeddings modules:
#' \describe{
#'   \item{FlairEmbeddings}{Contextual string embeddings capturing latent syntactic-semantic information beyond standard word embeddings.}
#'   \item{WordEmbeddings}{Classic word embeddings like GloVe or FastText.}
#'   \item{TransformerWordEmbeddings}{Word embeddings from transformer models such as BERT, RoBERTa, etc.}
#'   \item{TransformerDocumentEmbeddings}{Transformer-based embeddings for entire documents or sentences.}
#'   \item{StackedEmbeddings}{Combines multiple embeddings for a richer representation.}
#'   \item{DocumentPoolEmbeddings}{Provides a single embedding vector for an entire document based on the chosen operation mode (mean, max, etc.).}
#'   \item{BytePairEmbeddings}{Embeddings based on the Byte-Pair Encoding (BPE) mechanism used in subword tokenization.}
#'   \item{ELMoEmbeddings}{Deep contextual embeddings derived from the internal state of a pretrained bidirectional LSTM.}
#' }
#' Each embedding type offers unique features suitable for various NLP tasks. By understanding their differences and capabilities, R users can select
#' the appropriate embeddings to enhance their NLP models.
#'
#' @return The `flair.embeddings` module from Flair.
#'
#' @examples
#' \dontrun{
#' library(flaiR)
#' # Initialize FlairEmbeddings
#' FlairEmbeddings <- flair_embeddings()$FlairEmbeddings
#' embedding <- FlairEmbeddings('news-forward')
#' }
#'
#' \dontrun{
#' # Initialize WordEmbeddings
#' WordEmbeddings <- flair_embeddings()$WordEmbeddings
#' embedding <- WordEmbeddings('glove')
#' }
#'
#' \dontrun{
#' # Initialize TransformerWordEmbeddings
#' TransformerWordEmbeddings <- flair_embeddings()$TransformerWordEmbeddings
#' embedding <- TransformerWordEmbeddings('bert-base-uncased')
#' }
#'
#' \dontrun{
#' # Initialize TransformerDocumentEmbeddings
#' TransformerDocumentEmbeddings <- flair_embeddings()$TransformerDocumentEmbeddings
#' embedding <- TransformerDocumentEmbeddings('bert-base-uncased')
#' }
#'
#' \dontrun{
#' # Initialize StackedEmbeddings
#' StackedEmbeddings <- flair_embeddings()$StackedEmbeddings
#' WordEmbeddings <-  flair_embeddings()$WordEmbeddings
#' FlairEmbeddings <-  flair_embeddings()$FlairEmbeddings
#'
#' stacked_embeddings <- StackedEmbeddings(
#'                                        list(WordEmbeddings('glove'),
#'                                             FlairEmbeddings('news-forward'),
#'                                             FlairEmbeddings('news-backward')
#'                                             )
#'                                        )
#' }
#'
#' \dontrun{
#' # Initialize DocumentPoolEmbeddings
#' DocumentPoolEmbeddings <- flair_embeddings()$DocumentPoolEmbeddings
#' WordEmbeddings <- flair_embeddings()$WordEmbeddings
#' doc_embeddings <- DocumentPoolEmbeddings(list(WordEmbeddings('glove')))
#' }
#'
#'
#' @references
#' In Python's Flair library:
#' \preformatted{from flair.embeddings import * }
#'
#' @importFrom reticulate import
#'
#' @export
flair_embeddings <- function() {
  flair_embeddings <- .flair_import('flair.embeddings')
  return(flair_embeddings)
}


#' @title Initializing a Class for Flair's Forward and Backward Embeddings
#'
#' @description This function initializes Flair embeddings from flair.embeddings
#' module.
#'
#' @details
#' **Multi-Language Embeddings:**
#' \itemize{
#'   \item **multi-X**: Supports 300+ languages, sourced from the JW300 corpus.
#'   JW300 corpus, as proposed by Agić and Vulić (2019). The corpus is licensed under CC-BY-NC-SA.
#'   \item **multi-X-fast**: CPU-friendly version, trained on a mix of corpora in languages like English, German, French, Italian, Dutch, and Polish.
#' }
#'
#' **English Embeddings:**
#'
#' \itemize{
#'   \item **'news-X'**: Trained with 1 billion word corpus
#'   \item **'news-X-fast'**: Trained with 1 billion word corpus, CPU-friendly.
#'   \item **'mix-X'**: Trained with mixed corpus (Web, Wikipedia, Subtitles)
#'   \item **'pubmed-X'**: Added by @jessepeng: Trained with 5% of PubMed
#'   abstracts until 2015 (1150 hidden states, 3 layers)
#' }
#'
#' **Specific Language Embeddings:**
#'
#' \itemize{
#'   \item **'de-X'**: German. Trained with mixed corpus (Web, Wikipedia, Subtitles)
#'   \item **de-historic-ha-X**: German (historical). Added by
#'   @stefan-it: Historical German trained over Hamburger Anzeiger.
#'   \item **de-historic-wz-X**: German (historical). Added by
#'   @stefan-it: Historical German trained over Wiener Zeitung.
#'   \item **de-historic-rw-X**: German (historical). Added by
#'    @redewiedergabe: Historical German trained over 100 million tokens
#'   \item **de-impresso-hipe-v1-X**: In-domain data for the CLEF HIPE
#'   Shared task. In-domain data (Swiss and Luxembourgish newspapers) for
#'   CLEF HIPE Shared task. More information on the shared task can be found
#'   in this paper.
#'   \item **'no-X'**: Norwegian. Added by @stefan-it: Trained with
#'   Wikipedia/OPUS.
#'   \item **'nl-X'**: Dutch. Added by @stefan-it: Trained with Wikipedia/OPUS
#'   \item **'nl-v0-X'**: Dutch.Added by @stefan-it: LM embeddings (earlier version)
#'   \item **'ja-X'**: Japanese. Added by @frtacoa: Trained with 439M words
#'   of Japanese Web crawls (2048 hidden states, 2 layers)
#'
#'   \item **'fi-X'**: Finnish. Added by @stefan-it: Trained with Wikipedia/OPUS.
#'   \item **'fr-X'**: French. Added by @mhham: Trained with French Wikipedia
#'
#' }
#'
#' **Domain-Specific Embeddings:**
#'
#' \itemize{
#'   \item **'es-clinical-'**: Spanish (clinical). Added by @matirojasg:
#'   Trained with Wikipedia
#'   \item **'pubmed-X'**:English.  Added by @jessepeng: Trained with 5%
#'   of PubMed abstracts until 2015 (1150 hidden states, 3 layers)
#' }
#'
#' The above are examples. Ensure you reference the correct embedding
#' name and details for your application. Replace '*X*' with either
#' '*forward*' or '*backward*'. For a comprehensive list of embeddings,
#' please refer to:
#' [Flair Embeddings Documentation](https://github.com/flairNLP/flair/blob/master/resources/docs/embeddings/FLAIR_EMBEDDINGS.md).

#' @references
#' FlairEmbeddings from the Flair Python library. Python example usage:
#' \preformatted{
#' from flair.embeddings import FlairEmbeddings
#' flair_embedding_forward = FlairEmbeddings('news-forward')
#' flair_embedding_backward = FlairEmbeddings('news-backward')
#' }
#'
#' @param embeddings_type A character string specifying the type of embeddings to initialize. Options include: "news-forward", "news-backward".
#'
#' @return An instance of Flair's `FlairEmbeddings` class (from the
#' flair.embeddings module), loaded with the requested embeddings.
#'
#' @export
#'
#' @examples
#' \dontrun{
#' flair_embedding_forward <- flair_embeddings.FlairEmbeddings("news-forward")
#' flair_embedding_backward <- flair_embeddings.FlairEmbeddings("news-backward")
#' }
flair_embeddings.FlairEmbeddings <- function(embeddings_type = "news-forward") {
  flair_embeddings <- .flair_import('flair.embeddings')
  embeddings <- flair_embeddings$FlairEmbeddings(embeddings_type)
  return(embeddings)
}


#' @title Initializing a Class for Flair WordEmbeddings Class
#'
#' @description
#' This function interfaces with Python via reticulate to create a `WordEmbeddings`
#' object using the Flair library. Users select which pre-trained embeddings to load
#' by providing the appropriate ID string. Typically, a two-letter language code initializes
#' an embedding (e.g., 'en' for English, 'de' for German). By default, this loads FastText embeddings
#' trained over Wikipedia. For web crawl embeddings, use the '-crawl' suffix (e.g., 'de-crawl' for German).
#' English offers more options like 'en-glove', 'en-extvec', etc.
#'
#' Supported embeddings include:
#' \itemize{
#'   \item 'en-glove' or 'glove': English GloVe embeddings
#'   \item 'en-extvec' or 'extvec': English Komninos embeddings
#'   \item 'en-crawl' or 'crawl': English FastText web crawl embeddings
#'   \item 'en-twitter' or 'twitter': English Twitter embeddings
#'   \item 'en-turian' or 'turian': English Turian embeddings (small)
#'   \item 'en', 'en-news', or 'news': English FastText news and Wikipedia embeddings
#'   \item 'de': German FastText embeddings
#'   \item 'nl': Dutch FastText embeddings
#'   \item 'fr': French FastText embeddings
#'   \item 'it': Italian FastText embeddings
#'   \item 'es': Spanish FastText embeddings
#'   \item 'pt': Portuguese FastText embeddings
#'   \item 'ro': Romanian FastText embeddings
#'   \item 'ca': Catalan FastText embeddings
#'   \item 'sv': Swedish FastText embeddings
#'   \item 'da': Danish FastText embeddings
#'   \item 'no': Norwegian FastText embeddings
#'   \item 'fi': Finnish FastText embeddings
#'   \item 'pl': Polish FastText embeddings
#'   \item 'cz': Czech FastText embeddings
#'   \item 'sk': Slovak FastText embeddings
#'   \item 'sl': Slovenian FastText embeddings
#'   \item 'sr': Serbian FastText embeddings
#'   \item 'hr': Croatian FastText embeddings
#'   \item 'bg': Bulgarian FastText embeddings
#'   \item 'ru': Russian FastText embeddings
#'   \item 'ar': Arabic FastText embeddings
#'   \item 'he': Hebrew FastText embeddings
#'   \item 'tr': Turkish FastText embeddings
#'   \item 'fa': Persian FastText embeddings
#'   \item 'ja': Japanese FastText embeddings
#'   \item 'ko': Korean FastText embeddings
#'   \item 'zh': Chinese FastText embeddings
#'   \item 'hi': Hindi FastText embeddings
#'   \item 'id': Indonesian FastText embeddings
#'   \item 'eu': Basque FastText embeddings
#' }
#'
#' For example, to load German FastText embeddings, use 'de' as the `embeddings` parameter.
#'
#' @param embeddings The type of pre-trained embeddings to use. Defaults to "`glove`".
#'
#' @return An instance of Flair's `WordEmbeddings` class, loaded with the
#' requested pre-trained embeddings.
#'
#' @examples
#' \dontrun{
#' embedding <- flair_embeddings.WordEmbeddings("glove")
#' }
#'
#' @references
#' Python equivalent:
#' \preformatted{
#' from flair.embeddings import WordEmbeddings
#' embedding = WordEmbeddings('glove')
#' }
#'
#' @importFrom reticulate import
#'
#' @export
flair_embeddings.WordEmbeddings <- function(embeddings = "glove") {
  flair_embeddings <- .flair_import("flair.embeddings")
  WordEmbeddings <- flair_embeddings$WordEmbeddings
  embedding <- WordEmbeddings(embeddings)
  return(embedding)
}


#' @title Initializing a Class for TransformerDocumentEmbeddings
#'
#' @description This function interfaces with Python via reticulate to
#' create a `flair_embeddings.TransformerDocumentEmbeddings` object from
#' the flair.embeddings module.
#'
#' @param model A character string specifying the pre-trained model to use.
#' Defaults to 'bert-base-uncased'. This could be the name of the transformer
#' model, e.g., "bert-base-uncased", "gpt2-medium", etc. It can also be a path
#' to a pre-trained model.
#'
#' @param layers (Optional) Layers of the transformer model to use, as a
#' string. Layers are counted from the top with negative numbers: '-1' uses
#' only the last layer and '-1,-2,-3,-4' uses the top four layers. "all" uses
#' every hidden state the model returns, including the input embedding layer
#' (13 layers for `bert-base-uncased`: the embedding layer plus 12 transformer
#' layers). Defaults to "all"; Flair's own default is '-1'. When several layers
#' are selected, this wrapper concatenates them, because Flair's
#' `layer_mean` defaults to `FALSE` for document embeddings: the embedding
#' length is the number of layers times the model's hidden size. With the
#' defaults and `bert-base-uncased` each document vector therefore has
#' 13 * 768 = 9984 dimensions instead of 768. Pass `layer_mean = TRUE`
#' (through `...`) to average the selected layers instead, or use
#' `layers = "-1"`; both give 768 dimensions for `bert-base-uncased`.
#'
#' @param subtoken_pooling (Optional) Method of pooling to handle subtokens
#' (word pieces): 'first', 'last', 'first_last' or 'mean'. Defaults to 'mean'.
#' Flair uses subtoken pooling only for token-level embeddings, so this setting
#' does not change document vectors; use `cls_pooling` (through `...`) to choose
#' how document vectors are pooled.
#'
#' @param fine_tune Logical. Indicates if fine-tuning should be done when the
#' embeddings are used in a model that is trained. Defaults to FALSE; Flair's
#' own default is TRUE.
#' @param allow_long_sentences Logical. Allows longer sentences to be processed.
#' Defaults to TRUE; Flair's own default for document embeddings is FALSE.
#' In certain transformer models (like BERT), there is a maximum sequence
#' length. If this option is FALSE, Flair cuts off sentences that are too long.
#' If it is TRUE, Flair splits long sentences into smaller parts and later
#' combines the embeddings. With Flair's default `cls_pooling = "cls"`, Flair
#' logs a warning that long sentences are only beneficial for the 'mean' and
#' 'max' pooling types.
#'
#' @param memory_efficient Deprecated. Retained for compatibility and ignored;
#'   current Flair transformer embeddings do not accept this argument.
#'
#' @param use_context Logical. Whether to consider the surrounding context
#' in some processing step. Default is FALSE.
#'
#' @param ... Further arguments passed on to Flair's
#' `TransformerDocumentEmbeddings` constructor, for example
#' `layer_mean = TRUE` or `cls_pooling = "mean"`.
#'
#' @return An instance of Flair's `TransformerDocumentEmbeddings` class.
#'
#' @details This function provides an interface for R users to easily
#' access and utilize the power of Flair's TransformerDocumentEmbeddings.
#' It bridges the gap between Python's Flair library and R, enabling
#' R users to leverage state-of-the-art NLP models.
#'
#' The defaults of this wrapper differ from Flair's own defaults
#' (`layers = "-1"`, `layer_mean = FALSE`, `fine_tune = TRUE`,
#' `allow_long_sentences = FALSE`). To get the same embeddings as
#' `TransformerDocumentEmbeddings('bert-base-uncased')` in Python, call
#' `flair_embeddings.TransformerDocumentEmbeddings("bert-base-uncased",
#' layers = "-1", fine_tune = TRUE, allow_long_sentences = FALSE)`, or use
#' `flair_embeddings()$TransformerDocumentEmbeddings("bert-base-uncased")`
#' directly.
#'
#' @seealso
#' Flair's official GitHub repository: <https://github.com/flairNLP/flair>
#'
#' @examples
#' \dontrun{
#' # R defaults: all 13 layers concatenated (9984 dimensions for BERT base)
#' embedding <- flair_embeddings.TransformerDocumentEmbeddings("bert-base-uncased")
#'
#' # Average all layers instead (768 dimensions)
#' embedding <- flair_embeddings.TransformerDocumentEmbeddings(
#'   "bert-base-uncased", layer_mean = TRUE
#' )
#'
#' # Flair's own defaults
#' embedding <- flair_embeddings.TransformerDocumentEmbeddings(
#'   "bert-base-uncased", layers = "-1", fine_tune = TRUE,
#'   allow_long_sentences = FALSE
#' )
#' }
#'
#' @references
#' In Python's Flair library, the R defaults correspond to:
#' \preformatted{
#' from flair.embeddings import TransformerDocumentEmbeddings
#' embedding = TransformerDocumentEmbeddings('bert-base-uncased', layers='all',
#'                                           subtoken_pooling='mean',
#'                                           fine_tune=False,
#'                                           allow_long_sentences=True,
#'                                           use_context=False)
#' }
#'
#' @importFrom reticulate import
#' @export
flair_embeddings.TransformerDocumentEmbeddings <- function(model = "bert-base-uncased",
                                                           layers = "all",
                                                           subtoken_pooling = "mean",
                                                           fine_tune = FALSE,
                                                           allow_long_sentences = TRUE,
                                                           memory_efficient = NULL,
                                                           use_context = FALSE,
                                                           ...) {
  if (!is.null(memory_efficient)) {
    warning("memory_efficient is deprecated and ignored by current Flair.",
            call. = FALSE)
  }
  flair_embeddings <- .flair_import("flair.embeddings")
  TransformerDocumentEmbeddings <- flair_embeddings$TransformerDocumentEmbeddings
  embedding <- TransformerDocumentEmbeddings(model = model,
                                             layers = layers,
                                             subtoken_pooling = subtoken_pooling,
                                             fine_tune = fine_tune,
                                             allow_long_sentences = allow_long_sentences,
                                             use_context = use_context,
                                             ...)
  return(embedding)
}


#' @title Initializing a Class for TransformerWordEmbeddings
#'
#' @description This function interfaces with Python via reticulate to create
#' a `TransformerWordEmbeddings` object from the flair.embeddings module.
#'
#' @param model A character string specifying the pre-trained model to use.
#' Defaults to 'bert-base-uncased'. This could be the name of the transformer
#' model, e.g., "bert-base-uncased", "gpt2-medium", etc. It can also be a path
#' to a pre-trained model.
#'
#' @param layers (Optional) Layers of the transformer model to use, as a
#' string. Layers are counted from the top with negative numbers: '-1' uses
#' only the last layer and '-1,-2,-3,-4' uses the top four layers. "all" uses
#' every hidden state the model returns, including the input embedding layer
#' (13 layers for `bert-base-uncased`: the embedding layer plus 12 transformer
#' layers). Defaults to "all"; Flair's own default is '-1'. When several layers
#' are selected, Flair averages them, because its `layer_mean` defaults to
#' `TRUE` for word embeddings, so each token vector keeps the model's hidden
#' size (768 for `bert-base-uncased`). Pass `layer_mean = FALSE` (through
#' `...`) to concatenate the layers instead; the length is then the number of
#' layers times the hidden size (13 * 768 = 9984 with "all").
#'
#' @param subtoken_pooling (Optional) Method of pooling to handle subtokens.
#' This determines how subtokens (word pieces) are pooled into one embedding
#' for the original token. Options are 'first' (use first subtoken),
#' 'last' (use last subtoken), 'first_last' (concatenate first and last
#' subtokens, which doubles the embedding length), and 'mean' (average all
#' subtokens). Defaults to 'mean'; Flair's own default is 'first'.
#'
#' @param fine_tune Logical. Indicates if fine-tuning should be done when the
#' embeddings are used in a model that is trained. Defaults to FALSE; Flair's
#' own default is TRUE.
#' @param allow_long_sentences Logical. Allows longer sentences to be processed.
#' Defaults to TRUE, as in Flair. In certain transformer models (like BERT),
#' there is a maximum sequence length. If this option is FALSE, Flair cuts off
#' sentences that are too long. If it is TRUE, Flair splits long sentences into
#' smaller parts and later combines the embeddings.
#'
#' @param use_context Logical. Whether to consider the surrounding context
#' in some processing step. Default is FALSE.
#'
#' @param memory_efficient Deprecated. Retained for compatibility and ignored;
#'   current Flair transformer embeddings do not accept this argument.
#'
#' @param ... Further arguments passed on to Flair's
#' `TransformerWordEmbeddings` constructor, for example `layer_mean = FALSE`.
#'
#' @return An instance of Flair's `TransformerWordEmbeddings` class.
#'
#' @details This function provides an interface for R users to easily
#' access and utilize the power of Flair's TransformerWordEmbeddings.
#' It bridges the gap between Python's Flair library and R, enabling
#' R users to leverage state-of-the-art NLP models.
#'
#' The defaults of this wrapper differ from Flair's own defaults
#' (`layers = "-1"`, `subtoken_pooling = "first"`, `fine_tune = TRUE`). To get
#' the same embeddings as `TransformerWordEmbeddings('bert-base-uncased')` in
#' Python, call `flair_embeddings.TransformerWordEmbeddings("bert-base-uncased",
#' layers = "-1", subtoken_pooling = "first", fine_tune = TRUE)`, or use
#' `flair_embeddings()$TransformerWordEmbeddings("bert-base-uncased")`
#' directly.
#'
#' @seealso
#' Flair's official GitHub repository: <https://github.com/flairNLP/flair>
#'
#' @examples
#' \dontrun{
#' # R defaults: average of all 13 layers, mean subtoken pooling
#' embedding <- flair_embeddings.TransformerWordEmbeddings("bert-base-uncased")
#'
#' # Flair's own defaults
#' embedding <- flair_embeddings.TransformerWordEmbeddings(
#'   "bert-base-uncased", layers = "-1", subtoken_pooling = "first",
#'   fine_tune = TRUE
#' )
#' }
#'
#' @references
#' In Python's Flair library, the R defaults correspond to:
#' \preformatted{
#' from flair.embeddings import TransformerWordEmbeddings
#' embedding = TransformerWordEmbeddings('bert-base-uncased', layers='all',
#'                                       subtoken_pooling='mean',
#'                                       fine_tune=False,
#'                                       allow_long_sentences=True,
#'                                       use_context=False)
#' }
#'
#' @importFrom reticulate import
#'
#' @export
flair_embeddings.TransformerWordEmbeddings <- function(model = "bert-base-uncased",
                                                       layers = "all",
                                                       subtoken_pooling = "mean",
                                                       fine_tune = FALSE,
                                                       allow_long_sentences = TRUE,
                                                       memory_efficient = NULL,
                                                       use_context = FALSE,
                                                       ...) {
  if (!is.null(memory_efficient)) {
    warning("memory_efficient is deprecated and ignored by current Flair.",
            call. = FALSE)
  }
  flair_embeddings <- .flair_import("flair.embeddings")
  TransformerWordEmbeddings <- flair_embeddings$TransformerWordEmbeddings
  embedding <- TransformerWordEmbeddings(model = model,
                                         layers = layers,
                                         subtoken_pooling = subtoken_pooling,
                                         fine_tune = fine_tune,
                                         allow_long_sentences = allow_long_sentences,
                                         use_context = use_context,
                                         ...)
  return(embedding)
}

#' @title Initializing a Class for StackedEmbeddings
#'
#' @description
#' Creates a stacked embedding instance using multiple Flair token embeddings.
#'
#' @param embeddings_list A non-empty list of Flair token-level embedding
#' instances, such as those created by [flair_embeddings.WordEmbeddings()],
#' [flair_embeddings.FlairEmbeddings()] or
#' [flair_embeddings.TransformerWordEmbeddings()].
#'
#' @return
#' An instance of the StackedEmbeddings from the flair.embeddings module.
#'
#' @details
#' Flair's `StackedEmbeddings` combines token-level embeddings (subclasses of
#' Flair's `TokenEmbeddings`) into one token embedding. The function checks
#' that every element of the list is such an embedding and throws an error
#' otherwise. Document-level embeddings, such as
#' [flair_embeddings.TransformerDocumentEmbeddings()] or
#' `DocumentPoolEmbeddings`, cannot be stacked; to get one vector per document,
#' stack the token embeddings first and pass the stack to a document embedding
#' such as `flair_embeddings()$DocumentPoolEmbeddings`.
#'
#' @examples
#' \dontrun{
#' glove_embedding <- flair_embeddings.WordEmbeddings("glove")
#' fasttext_embedding <- flair_embeddings.WordEmbeddings("en")
#' stacked_embedding <- flair_embeddings.StackedEmbeddings(list(glove_embedding, fasttext_embedding))
#'
#' # One vector per document from the stacked token embeddings
#' DocumentPoolEmbeddings <- flair_embeddings()$DocumentPoolEmbeddings
#' document_embedding <- DocumentPoolEmbeddings(stacked_embedding)
#' }
#'
#' @importFrom reticulate py_get_attr
#' @importFrom reticulate import
#'
#' @export
flair_embeddings.StackedEmbeddings <- function(embeddings_list) {
  # Ensure that embeddings_list is a list
  if (!is.list(embeddings_list)) {
    stop("embeddings_list should be a list of Flair embeddings.")
  }
  if (length(embeddings_list) == 0L) {
    stop("embeddings_list should be a list of Flair embeddings, but it is empty.")
  }

  flair_embeddings <- .flair_import("flair.embeddings")
  isinstance <- reticulate::import_builtins()$isinstance

  # Ensure all elements in the list are Flair token embeddings
  for (embedding in embeddings_list) {
    if (!inherits(embedding, "python.builtin.object")) {
      stop(paste0("embeddings_list should contain Flair embedding objects, ",
                  "but it contains an R object of class '",
                  class(embedding)[1L], "'. Create the embeddings first, e.g. ",
                  "with flair_embeddings.WordEmbeddings()."))
    }

    # Get the class name of the Python object
    class_name <- py_get_attr(embedding, "__class__")$`__name__`

    # StackedEmbeddings combines token-level embeddings only.
    if (isinstance(embedding, flair_embeddings$TokenEmbeddings)) {
      next
    }
    if (isinstance(embedding, flair_embeddings$DocumentEmbeddings)) {
      stop(paste0("The embedding of type ", class_name, " is a document-level ",
                  "embedding. StackedEmbeddings can only combine token-level ",
                  "embeddings (e.g. WordEmbeddings, FlairEmbeddings or ",
                  "TransformerWordEmbeddings). To get one vector per document, ",
                  "stack the token embeddings first and pass the stack to a ",
                  "document embedding such as DocumentPoolEmbeddings."))
    }
    stop(paste("The embedding of type", class_name,
               "is not a recognized Flair token embedding."))
  }

  # Create the stacked embedding
  StackedEmbeddings <- flair_embeddings$StackedEmbeddings
  embedding <- StackedEmbeddings(embeddings = embeddings_list)

  return(embedding)
}
