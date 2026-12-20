#' @title Check if Tagger is Valid
#'
#' @description Internal function to verify if the provided tagger is valid
#' and has the required methods.
#'
#' @param tagger A Flair tagger object to check
#' @return Logical indicating if the tagger is valid
#' @keywords internal
check_tagger <- function(tagger) {
  if (is.null(tagger)) {
    stop("Tagger cannot be NULL. Please provide a valid Flair tagger object.",
         "\nExample: tagger_ner <- load_tagger_ner('ner')")
  }

  # Check if tagger has required methods
  required_methods <- c("predict", "to")
  has_methods <- sapply(required_methods, function(method) {
    !is.null(tagger[[method]]) && is.function(tagger[[method]])
  })

  if (!all(has_methods)) {
    missing_methods <- required_methods[!has_methods]
    stop("Invalid tagger object. Missing required methods: ",
         paste(missing_methods, collapse = ", "))
  }

  return(TRUE)
}

#' @title Extract Named Entities from Texts with Batch Processing
#'
#' @description This function processes texts in batches and extracts named entities
#' using the Flair NLP library. It supports both standard NER and OntoNotes models,
#' with options for batch processing and GPU acceleration.
#'
#' @details
#' Texts are passed to the tagger `batch_size` at a time in a single
#' `predict()` call. Texts of similar length are batched together, and the
#' result keeps the order of `texts`. Each text is predicted on its own,
#' without the other texts of its batch as context, so the entities found do
#' not depend on `batch_size` (scores can differ in the last decimals).
#' Entities are read from the tagger's own annotation layer
#' (`tagger$label_type`), so models whose layer is not called `"ner"` work too.
#'
#' Texts that are `NA`, empty or contain only white space give one row with
#' `NA` in `entity`, `tag` and `score`. Texts whose `doc_id` is `NA` are still
#' processed. If a text cannot be processed, a warning gives its position in
#' `texts` and its `doc_id`, and the text gets a row of `NA` values.
#'
#' With the default `device = NULL`, prediction runs on the device the tagger
#' is on, and Flair's global device (`flair.device`, on which Flair builds its
#' input tensors) is set to match it for the call. Flair loads models onto
#' `flair.device`: the first CUDA GPU when one is available, or the device
#' chosen with [flair_device()] before the model was loaded. When `device` is
#' given, the tagger and `flair.device` are both set to `device` for the
#' call. When the function returns, both are restored, so the tagger you
#' passed in stays on the device it was on. To avoid moving a model on every
#' call, move it once with `tagger$to(flair_device("cuda:0"))` (for example)
#' and leave `device = NULL`.
#'
#' @param texts A character vector containing the texts to process.
#' @param doc_ids A character or numeric vector containing the document IDs
#' corresponding to each text.
#' @param tagger A Flair tagger object for named entity recognition. Must be provided
#' by the user. Can be created using load_tagger_ner() with different models:
#' \itemize{
#'   \item Standard NER: tagger_ner <- load_tagger_ner('ner')
#'   \item OntoNotes: tagger_ner <- load_tagger_ner('flair/ner-english-ontonotes')
#'   \item Large model: tagger_ner <- load_tagger_ner('flair/ner-english-large')
#' }
#' @param show.text_id A logical value. If TRUE, includes the actual text from
#' which the entity was extracted. Default is FALSE.
#' @param gc.active A logical value. If TRUE, runs the garbage collector after
#' each batch. Default is FALSE.
#' @param batch_size An integer specifying how many texts are passed to the
#' tagger in one `predict()` call (Flair's `mini_batch_size`). Larger batches
#' are usually faster, especially on a GPU, but use more memory. Because Flair
#' pads each text to the longest text in its batch, a CPU run over texts of
#' very different lengths can be faster with smaller batches; `batch_size = 1`
#' predicts one text at a time. Default is 5.
#' @param device `NULL` (the default) to run on the device the tagger is on,
#' or a character string naming the computation device for this call: "cpu",
#' "cuda" or "cuda:0", "cuda:1", etc. for NVIDIA GPUs, or "mps" for Apple
#' silicon Macs. A device that is not available falls back to the CPU with a
#' warning.
#' @param verbose A logical value. If TRUE, prints processing progress. Default is FALSE.
#'
#' @return A data table with columns:
#' \describe{
#'   \item{doc_id}{Character or numeric. The ID of the document from which the
#'   entity was extracted.}
#'   \item{text_id}{Character. The complete text from which the entity was
#'   extracted. Only included when show.text_id = TRUE.}
#'   \item{entity}{Character. The actual named entity text that was extracted.
#'   Will be NA if no entity was found.}
#'   \item{tag}{Character. The category of the named entity.}
#'   \item{score}{Numeric. Confidence score of the prediction.}
#' }
#'
#' @examples
#' \dontrun{
#' library(reticulate)
#' library(flaiR)
#'
#' # Using standard NER model
#' tagger_std <- load_tagger_ner('ner')
#'
#' texts <- c(
#'   "John Smith works at Google in New York.",
#'   "The Eiffel Tower was built in 1889."
#' )
#' doc_ids <- c("doc1", "doc2")
#'
#' results <- get_entities(
#'   texts = texts,
#'   doc_ids = doc_ids,
#'   tagger = tagger_std,
#'   batch_size = 2,
#'   verbose = TRUE
#' )
#' }
#'
#' @importFrom data.table data.table rbindlist :=
#' @importFrom reticulate import
#' @export
get_entities <- function(texts, doc_ids = NULL, tagger, show.text_id = FALSE,
                         gc.active = FALSE, batch_size = 5, device = NULL,
                         verbose = FALSE) {
  # 声明所有会用到的变量
  text_id <- entity <- tag <- score <- NULL

  if (verbose) {
    message("Starting entity extraction process...")
    message("Checking tagger...")
  }

  # Check tagger
  check_tagger(tagger)

  if (verbose) {
    message("Tagger validation successful")
    message("Number of texts to process: ", length(texts))
    message("Batch size: ", batch_size)
    message("Device: ", if (is.null(device)) "the tagger's device" else device)
  }

  # Check environment and parameters
  check_prerequisites()
  check_batch_size(batch_size)
  check_show.text_id(show.text_id)
  if (!is.null(device)) device <- check_device(device, verbose = verbose)

  # Check and prepare texts and doc_ids
  texts_and_ids <- check_texts_and_ids(texts, doc_ids)
  texts <- texts_and_ids$texts
  doc_ids <- texts_and_ids$doc_ids

  # Run on the checked device (NULL: the tagger's own device); restore the
  # caller's tagger and flair.device however this function exits.
  restore_device <- .use_flair_device(tagger, device)
  on.exit(restore_device(), add = TRUE)

  label_type <- .tagger_label_type(tagger, default = "ner")
  mini_batch_size <- as.integer(batch_size)

  Sentence <- reticulate::import("flair")$data$Sentence

  # Report failures by position in `texts` and by document ID.
  warn_text <- function(index, doc_id, problem) {
    warning(sprintf("Error processing text %d (doc_id: %s): %s", index,
                    if (is.na(doc_id)) "NA" else as.character(doc_id), problem),
            call. = FALSE)
  }

  # Keep each text on its own: Flair would otherwise use the neighbouring
  # texts of a batch as context for models that read context.
  isolate_sentence <- function(sentence) {
    if (inherits(sentence, "python.builtin.object")) {
      reticulate::py_set_attr(sentence, "_has_context", TRUE)
    }
    invisible(sentence)
  }

  # Preserve document identity and the requested schema for every outcome.
  empty_result <- function(doc_id, text) {
    result <- data.table::data.table(
      doc_id = doc_id,
      entity = NA_character_,
      tag = NA_character_,
      score = NA_real_
    )
    if (isTRUE(show.text_id)) {
      result[, "text_id" := as.character(text)]
    }
    result
  }

  # Helper function for progress bar
  create_progress_bar <- function(current, total, width = 50) {
    percent <- current / total
    filled <- round(width * percent)
    empty <- width - filled
    bar <- paste0(
      "[",
      strrep("=", filled),
      ">",
      strrep(" ", empty),
      "] ",
      sprintf("%3d%%", round(percent * 100))
    )
    return(bar)
  }

  # Entities found in one predicted sentence
  extract_entities <- function(sentence, doc_id, text) {
    entities <- sentence$get_spans(label_type)

    if (length(entities) == 0) {
      return(empty_result(doc_id, text))
    }

    labels <- lapply(entities, function(e) e$get_label(label_type))

    # Create data table with entity information
    dt <- data.table::data.table(
      doc_id = rep(doc_id, length(entities)),
      entity = vapply(entities, function(e) e$text, character(1)),
      tag = vapply(labels, function(l) l$value, character(1)),
      score = vapply(labels, function(l) l$score, numeric(1))
    )

    if (isTRUE(show.text_id)) {
      dt[, "text_id" := text]
    }

    dt
  }

  # Process batch of texts and extract entities. `batch_index` holds the
  # positions of the batch's texts in `texts`. Returns one result per text.
  process_batch <- function(batch_texts, batch_doc_ids, batch_index, batch_num,
                            total_batches) {
    if (verbose) {
      progress_text <- sprintf("\rBatch %d/%d %s Processing %d texts...",
                               batch_num, total_batches,
                               create_progress_bar(batch_num, total_batches),
                               length(batch_texts))
      cat(progress_text)
    }

    results_list <- vector("list", length(batch_texts))
    sentences <- list()
    positions <- integer()

    for (i in seq_along(batch_texts)) {
      text <- batch_texts[[i]]
      doc_id <- batch_doc_ids[[i]]

      if (is.na(text)) {
        if (verbose) message(sprintf("Skipping NA text %d", batch_index[[i]]))
        results_list[[i]] <- empty_result(doc_id, text)
        next
      }

      sentence <- tryCatch(Sentence(text), error = function(e) {
        warn_text(batch_index[[i]], doc_id, conditionMessage(e))
        NULL
      })
      if (is.null(sentence)) {
        results_list[[i]] <- empty_result(doc_id, text)
        next
      }
      sentences[[length(sentences) + 1L]] <- isolate_sentence(sentence)
      positions <- c(positions, i)
    }

    # Predict the whole batch at once. If that fails, predict the texts one by
    # one so that a single bad text cannot take its batch down with it.
    failed <- rep(FALSE, length(sentences))
    if (length(sentences) > 0) {
      batch_ok <- tryCatch({
        tagger$predict(sentences, mini_batch_size = mini_batch_size)
        TRUE
      }, error = function(e) FALSE)

      if (!batch_ok) {
        for (k in seq_along(sentences)) {
          i <- positions[[k]]
          failed[[k]] <- tryCatch({
            tagger$predict(sentences[[k]])
            FALSE
          }, error = function(e) {
            warn_text(batch_index[[i]], batch_doc_ids[[i]], conditionMessage(e))
            TRUE
          })
        }
      }
    }

    for (k in seq_along(sentences)) {
      i <- positions[[k]]
      text <- batch_texts[[i]]
      doc_id <- batch_doc_ids[[i]]
      results_list[[i]] <- if (failed[[k]]) {
        empty_result(doc_id, text)
      } else {
        tryCatch(extract_entities(sentences[[k]], doc_id, text),
                 error = function(e) {
                   warn_text(batch_index[[i]], doc_id, conditionMessage(e))
                   empty_result(doc_id, text)
                 })
      }
    }

    if (verbose) {
      cat("\r", strrep(" ", 80), "\r")  # Clear current line
      cat(sprintf("Batch %d/%d completed\n", batch_num, total_batches))
    }

    return(results_list)
  }

  # Process all batches. Flair pads every text in a batch to the longest one,
  # so batch texts of similar length together; results keep the input order.
  run_order <- order(nchar(as.character(texts), type = "bytes"), na.last = TRUE)
  num_batches <- ceiling(length(texts) / batch_size)
  all_results <- vector("list", length(texts))
  for (b in seq_len(num_batches)) {
    start_idx <- (b - 1) * batch_size + 1
    end_idx <- min(b * batch_size, length(texts))
    batch_index <- run_order[start_idx:end_idx]

    all_results[batch_index] <- process_batch(
      texts[batch_index],
      doc_ids[batch_index],
      batch_index,
      b,
      num_batches
    )

    # Run garbage collection if requested
    if (gc.active) {
      check_and_gc(gc.active, msg = if (verbose) {
        sprintf("Garbage collection after batch %d/%d", b, num_batches)
      })
    }
  }

  # Combine all results
  final_results <- rbindlist(all_results, fill = TRUE)

  # Final summary
  if (verbose) {
    total_entities <- nrow(final_results[!is.na(entity)])
    message("\n", strrep("=", 60))
    message("Processing Summary:")
    message(strrep("-", 60))
    message(sprintf("Total texts processed:     %d", length(texts)))
    message(sprintf("Total entities found:      %d", total_entities))
    message(sprintf("Average entities per text: %.1f", total_entities/length(texts)))
    message(strrep("=", 60))
  }

  return(final_results)
}
