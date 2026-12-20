#' @title Load and Configure NER Tagger
#'
#' @description Loads a Named Entity Recognition model from Flair and displays
#' its tag dictionary. Supports both standard NER and OntoNotes models.
#'
#' @param model_name Character string specifying the model to load.
#' Can be "ner" (default), "flair/ner-english-large", or "flair/ner-english-ontonotes"
#' @param show_tags Logical, whether to display the tag dictionary.
#' Default is TRUE. The dictionary is printed with [message()], so it can be
#' silenced with [suppressMessages()].
#'
#' @return A Flair SequenceTagger model object
#'
#' @section Security:
#' Flair model files are Python pickle files. Flair loads them with
#' `torch.load(..., weights_only = FALSE)`, which can run arbitrary Python
#' code stored in the file. Only load models from sources you trust, such as
#' Flair's own pretrained models or models you trained yourself, and do not
#' load model files or Hugging Face repositories from unknown authors.
#'
#' @examples
#' \dontrun{
#' # Load the default English NER model and print its tag dictionary
#' tagger_ner <- load_tagger_ner("ner")
#'
#' # Load an OntoNotes model without printing the tag dictionary
#' tagger_onto <- load_tagger_ner("flair/ner-english-ontonotes-fast",
#'                                show_tags = FALSE)
#'
#' # The tag dictionary is printed as messages, so it can be silenced
#' tagger_ner <- suppressMessages(load_tagger_ner("ner"))
#' }
#'
#' @seealso [get_tagger_tags()] to get the tags of a loaded model by category,
#' [get_entities()] to tag texts with the loaded model.
#'
#' @export
load_tagger_ner <- function(model_name = "ner", show_tags = TRUE) {
  if (is.null(model_name)) {
    model_name <- "ner"
    message("Model name is not specified. Using default 'ner' model.")
  }

  SequenceTagger <- flair_models()$SequenceTagger

  # Load the model
  tryCatch({
    tagger <- SequenceTagger$load(model_name)

    # Extract and organize tags if requested
    if (show_tags) {
      tag_dict <- tagger$label_dictionary
      tag_list <- tag_dict$get_items()

      # Group tags by category (supporting both standard and OntoNotes)
      categories <- list(
        special = grep("^<.*>$|^O$", tag_list, value = TRUE),
        person = .ner_tags_with_label(tag_list, c("PER", "PERSON")),
        organization = .ner_tags_with_label(tag_list, "ORG"),
        location = .ner_tags_with_label(tag_list, c("LOC", "GPE")),
        time = .ner_tags_with_label(tag_list, c("TIME", "DATE")),
        numbers = .ner_tags_with_label(tag_list, c("CARDINAL", "ORDINAL", "PERCENT",
                                                   "MONEY", "QUANTITY")),
        groups = .ner_tags_with_label(tag_list, "NORP"),  # Nationalities, religious or political groups
        facilities = .ner_tags_with_label(tag_list, "FAC"),  # Buildings, airports, highways, bridges
        products = .ner_tags_with_label(tag_list, "PRODUCT"),
        events = .ner_tags_with_label(tag_list, "EVENT"),
        art = .ner_tags_with_label(tag_list, "WORK_OF_ART"),
        languages = .ner_tags_with_label(tag_list, "LANGUAGE"),
        laws = .ner_tags_with_label(tag_list, "LAW"),
        misc = .ner_tags_with_label(tag_list, "MISC")
      )
      # Keep tags of any other entity type visible
      categories$other <- setdiff(tag_list, unlist(categories, use.names = FALSE))

      # Print organized output
      message("\nNER Tagger Dictionary:")
      message("========================================")
      message(sprintf("Total tags: %d", length(tag_list)))
      message(sprintf("Model: %s", model_name))
      message("----------------------------------------")

      # Print categories with tags
      for (cat_name in names(categories)) {
        tags <- categories[[cat_name]]
        if (length(tags) > 0) {
          # Format category name
          formatted_name <- gsub("_", " ", tools::toTitleCase(cat_name))
          message(sprintf("%-15s: %s",
                          formatted_name,
                          paste(tags, collapse = ", ")))
        }
      }

      message("----------------------------------------")
      message("Tag scheme: BIOES")
      message("B-: Beginning of multi-token entity")
      message("I-: Inside of multi-token entity")
      message("O: Outside (not part of any entity)")
      message("E-: End of multi-token entity")
      message("S-: Single token entity")
      message("========================================")
    }

    return(tagger)

  }, error = function(e) {
    stop(sprintf(
      "Error loading model: %s\nPlease check:\n - Model name is correct\n - Internet connection is stable\n - You have sufficient permissions\nError: %s",
      model_name, e$message
    ))
  })
}


#' @title Extract Model Tags
#'
#' @description Helper function to extract and categorize tags from a loaded Flair
#' SequenceTagger model. The tags are grouped into categories such as person,
#' organization, location, and miscellaneous.
#'
#' @param tagger A loaded Flair SequenceTagger model
#'
#' @return A list of tags grouped by category. Tags are assigned by their
#' exact entity label (the part after the `B-`, `I-`, `E-` or `S-` prefix):
#' \describe{
#'   \item{all}{Complete list of all available tags}
#'   \item{special}{Special tags like <unk>, O, <START>, <STOP>}
#'   \item{person}{Person tags: `PER` (CoNLL models, e.g. B-PER, I-PER) or
#'   `PERSON` (OntoNotes models, e.g. B-PERSON)}
#'   \item{organization}{Organization tags (`ORG`, e.g. B-ORG, E-ORG)}
#'   \item{location}{Location tags (`LOC`, e.g. B-LOC, S-LOC). OntoNotes `GPE`
#'   tags (countries, cities, states) are not included; find them in `all`.}
#'   \item{misc}{Miscellaneous entity tags (`MISC`)}
#' }
#'
#' @details
#' The tags follow the BIOES (Begin, Inside, Outside, End, Single) scheme:
#' \itemize{
#'   \item B-: Beginning of multi-token entity (e.g., B-PER in "John Smith")
#'   \item I-: Inside of multi-token entity (e.g., I-PER for "Ann" in
#'   "Mary Ann Smith")
#'   \item O: Outside of any entity
#'   \item E-: End of multi-token entity (e.g., E-PER in "John Smith")
#'   \item S-: Single token entity (e.g., S-LOC in "Paris")
#' }
#'
#' @examples
#' \dontrun{
#' # Load a NER model
#' tagger <- load_tagger_ner("flair/ner-english-large")
#'
#' # Extract all tags
#' tags <- get_tagger_tags(tagger)
#'
#' # Access specific tag categories
#' print(tags$person)      # All person-related tags
#' print(tags$location)    # All location-related tags
#'
#' # Example usage with text annotation
#' # B-PER E-PER    O    O  S-ORG
#' # "John Smith works at Google"
#'
#' # B-LOC  E-LOC   O   B-ORG    E-ORG
#' # "New   York    is  United   Nations headquarters"
#'
#' # Use tags to filter entities found by get_entities()
#' results <- get_entities(
#'   texts = "John Smith works at Google in New York.",
#'   doc_ids = "doc1",
#'   tagger = tagger
#' )
#' # get_entities() reports entity labels without the BIOES prefix
#' # (e.g. "PER"), so remove the prefix before filtering
#' person_labels <- unique(sub("^[BIES]-", "", tags$person))
#' org_labels <- unique(sub("^[BIES]-", "", tags$organization))
#' person_entities <- results[results$tag %in% person_labels, ]
#' org_entities <- results[results$tag %in% org_labels, ]
#' }
#'
#' @seealso
#' \code{\link{load_tagger_ner}} for loading the NER model
#'
#' @export
get_tagger_tags <- function(tagger) {
  tag_dict <- tagger$label_dictionary
  tag_list <- tag_dict$get_items()

  list(
    all = tag_list,
    special = grep("^<.*>$|^O$", tag_list, value = TRUE),
    person = .ner_tags_with_label(tag_list, c("PER", "PERSON")),
    organization = .ner_tags_with_label(tag_list, "ORG"),
    location = .ner_tags_with_label(tag_list, "LOC"),
    misc = .ner_tags_with_label(tag_list, "MISC")
  )
}


#' @title Select NER Tags by Entity Label
#'
#' @description Internal helper that returns the tags whose entity label, i.e.
#' the tag without a leading `B-`, `I-`, `E-` or `S-` prefix, exactly matches
#' one of `labels`. For example, `"PER"` matches `"B-PER"` and `"S-PER"` but
#' not `"B-PERCENT"`.
#'
#' @param tags Character vector of tags from a tagger's label dictionary.
#' @param labels Character vector of entity labels to keep.
#'
#' @return The matching elements of `tags`, in their original order.
#' @keywords internal
#' @noRd
.ner_tags_with_label <- function(tags, labels) {
  tags[sub("^[BIES]-", "", tags) %in% labels]
}


#' @title Load POS (Part-of-Speech) Tagger Model
#'
#' @description Loads a Part-of-Speech tagging model from Flair and displays
#' its tag dictionary in organized categories.
#'
#' @param model_name Character string specifying the model to load.
#' Default is "pos-fast".
#' @param show_tags Logical, whether to display the tag dictionary.
#' Default is TRUE. The dictionary is printed with [message()], so it can be
#' silenced with [suppressMessages()].
#'
#' @return A Flair tagger model object for POS tagging
#'
#' @inheritSection load_tagger_ner Security
#'
#' @examples
#' \dontrun{
#' # Load the default English POS model and print its tag dictionary
#' tagger_pos <- load_tagger_pos("pos-fast")
#'
#' # Load a universal POS model without printing the tag dictionary
#' tagger_upos <- load_tagger_pos("upos-fast", show_tags = FALSE)
#'
#' # The tag dictionary is printed as messages, so it can be silenced
#' tagger_pos <- suppressMessages(load_tagger_pos("pos-fast"))
#' }
#'
#' @seealso [get_pos()] to tag texts with the loaded model.
#'
#' @export
load_tagger_pos <- function(model_name = "pos-fast", show_tags = TRUE) {
  if (is.null(model_name)) {
    model_name <- "pos-fast"
    message("Model name not specified. Using default 'pos-fast' model.")
  }

  Classifier <- .flair_import("flair.nn")$Classifier

  # Load the model
  tryCatch({
    message("Loading POS tagger model: ", model_name)
    tagger <- Classifier$load(model_name)

    # Display tag dictionary if requested
    if (show_tags) {
      tag_dict <- tagger$label_dictionary
      tag_list <- tag_dict$get_items()

      # Group tags by category
      categories <- list(
        special = grep("^<.*>$|^O$", tag_list, value = TRUE),  # Special tags
        noun = grep("^NN|^PRP|^WP|^EX", tag_list, value = TRUE),  # Nouns, pronouns
        verb = grep("^VB|^MD", tag_list, value = TRUE),  # Verbs, modals
        adj = grep("^JJ|^POS", tag_list, value = TRUE),  # Adjectives
        adv = grep("^RB|^WRB", tag_list, value = TRUE),  # Adverbs
        det = grep("^DT|^WDT|^PDT", tag_list, value = TRUE),  # Determiners
        prep = grep("^IN|^TO", tag_list, value = TRUE),  # Prepositions
        conj = grep("^CC", tag_list, value = TRUE),  # Conjunctions
        num = grep("^CD", tag_list, value = TRUE),  # Numbers
        punct = grep("^[[:punct:]]|^-[LR]RB-|^HYPH|^NFP", tag_list, value = TRUE),  # Punctuation
        other = grep("^FW|^SYM|^ADD|^XX|^UH|^LS|^\\$", tag_list, value = TRUE)  # Others
      )

      # Print organized output
      message("\nPOS Tagger Dictionary:")
      message("========================================")
      message(sprintf("Total tags: %d", length(tag_list)))
      message("----------------------------------------")

      # Print each category
      if (length(categories$special) > 0)
        message(paste("Special:      ", paste(categories$special, collapse = ", ")))
      if (length(categories$noun) > 0)
        message(paste("Nouns:        ", paste(categories$noun, collapse = ", ")))
      if (length(categories$verb) > 0)
        message(paste("Verbs:        ", paste(categories$verb, collapse = ", ")))
      if (length(categories$adj) > 0)
        message(paste("Adjectives:   ", paste(categories$adj, collapse = ", ")))
      if (length(categories$adv) > 0)
        message(paste("Adverbs:      ", paste(categories$adv, collapse = ", ")))
      if (length(categories$det) > 0)
        message(paste("Determiners:  ", paste(categories$det, collapse = ", ")))
      if (length(categories$prep) > 0)
        message(paste("Prepositions: ", paste(categories$prep, collapse = ", ")))
      if (length(categories$conj) > 0)
        message(paste("Conjunctions: ", paste(categories$conj, collapse = ", ")))
      if (length(categories$num) > 0)
        message(paste("Numbers:      ", paste(categories$num, collapse = ", ")))
      if (length(categories$punct) > 0)
        message(paste("Punctuation:  ", paste(categories$punct, collapse = ", ")))
      if (length(categories$other) > 0)
        message(paste("Others:       ", paste(categories$other, collapse = ", ")))

      message("----------------------------------------")
      message("Common POS Tag Meanings:")
      message("NN*: Nouns (NNP: Proper, NNS: Plural)")
      message("VB*: Verbs (VBD: Past, VBG: Gerund)")
      message("JJ*: Adjectives (JJR: Comparative)")
      message("RB*: Adverbs")
      message("PRP: Pronouns, DT: Determiners")
      message("IN: Prepositions, CC: Conjunctions")
      message("========================================")
    }

    return(tagger)

  }, error = function(e) {
    stop(sprintf(
      "Error loading POS model: %s\n Please check:\n - Model name is correct\n - Internet connection is stable\n - You have sufficient permissions\nError: %s",
      model_name, e$message
    ))
  })
}
