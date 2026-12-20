#' @title Set Flair Device
#'
#' @description This function sets the device for the Flair Python library.
#' It allows you to set the device to use CPU, an NVIDIA GPU (such as cuda:0
#' or cuda:1), or the Apple silicon GPU (mps, also written mps:0; PyTorch
#' exposes a single MPS device).
#'
#' @param device A character string specifying the device.
#' Valid options include: "cpu", "cuda", "cuda:0", "cuda:1", ..., and "mps"
#' (or "mps:0").
#'
#' @details Flair loads models onto this device, so call `flair_device()`
#' before loading a model, or move a loaded model with
#' `model$to(flair_device(...))`. By default, [get_entities()] runs on the
#' device its tagger is on and sets the Flair device to match for the
#' duration of the call; its `device` argument moves the tagger to another
#' device for one call. The previous device is restored afterwards.
#'
#' @return The set device for Flair.
#'
#' @importFrom reticulate import
#'
#' @export
#'
#' @examples
#' \dontrun{
#' flair_device("cpu")    # Set device to CPU
#' flair_device("cuda")   # Set device to GPU (if available)
#' flair_device("mps:0")  # Set device to MPS device 0 (if available on Mac)
#' }
flair_device <- function(device = "cpu") {
  ## ---------------------------------------------------------------------------
  ## Set Flair Device
  ##
  ## Args:
  ##   device (str): A character string specifying the device.
  ##   Valid options include: "cpu", "cuda", "cuda:<n>", "mps" (or "mps:0").
  ##
  ## Returns:
  ##   python module: the set device for Flair.
  ## ---------------------------------------------------------------------------
  flair <- import("flair")
  flair$device <- flair$torch$device(device)
  return(flair$device)
}
