#' @title Import Flair's Neural Network Module
#'
#' @description
#' This function provides an interface to the `flair.nn` module from the Flair library.
#'
#' The `flair.nn` module encompasses various sub-modules such as:
#' \itemize{
#'   \item decoder
#'   \item distance
#'   \item dropout
#'   \item loss
#'   \item model
#'   \item multitask
#'   \item recurrent
#'   \item Model
#'   \item Classifier
#'   \item PrototypicalDecoder
#'   \item LockedDropout
#'   \item WordDropout
#' }
#'
#' @return A reference to Flair's neural network module (`flair.nn`).
#'
#' @export
#'
#' @importFrom reticulate import
#'
#' @examples
#' \dontrun{
#'   flair_nn_module <- flair_nn()
#'   Classifier <- flair_nn_module$Classifier
#' }
flair_nn <- function() {
  flair_nn_module <- .flair_import('flair.nn')
  return(flair_nn_module)
}


#' @title Access Flair's Classifier Class
#'
#' @description This function interfaces with Python via the reticulate package
#' to return the `Classifier` class from the Flair library.
#'
#' @return The Python class `flair.nn.Classifier` (not an instance).
#' `Classifier` is an abstract base class and cannot be instantiated directly;
#' use its `$load()` method to load a trained Flair model, which returns an
#' instance of the matching model class (for example a `SequenceTagger` or a
#' `TextClassifier`).
#'
#' @inheritSection load_tagger_ner Security
#'
#' @examples
#' \dontrun{
#' Classifier <- flair_nn.Classifier()
#' tagger <- Classifier$load("pos-fast")
#' }
#'
#' @references
#' Python equivalent:
#' \preformatted{
#' from flair.nn import Classifier
#' }
#'
#' @importFrom reticulate import
#'
#' @export
flair_nn.Classifier <- function() {
  flair_nn <- .flair_import('flair.nn')
  classifier <- flair_nn$Classifier
  return(classifier)
}

