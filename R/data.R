#' @title UK House of Commons Immigration Debate Data
#'
#' @description A dataset containing speeches and debates from the UK House of Commons on the
#' topic of immigration in 2010.
#'
#' @format A data frame (tibble) with 125 rows and 12 variables:
#' \describe{
#'   \item{date}{Date of the speech, Date}
#'   \item{agenda}{Agenda item or subject of the speech, character}
#'   \item{speechnumber}{Running number of the speech within a sitting day;
#'   unique only together with \code{date}, numeric}
#'   \item{speaker}{Name of the person giving the speech, character}
#'   \item{party}{Political party of the speaker, character}
#'   \item{party.facts.id}{Party Facts identifier of the speaker's party, numeric}
#'   \item{chair}{Whether the speaker was chairing the session (\code{FALSE} for
#'   every speech in this dataset), logical}
#'   \item{terms}{Number of terms (words) in the speech, numeric}
#'   \item{text}{Text of the speech, character}
#'   \item{parliament}{Parliament identifier (\code{"UK-HouseOfCommons"}), character}
#'   \item{iso3country}{ISO 3166-1 alpha-3 code of the country (\code{"GBR"}), character}
#'   \item{year}{Year when the speech was made (2010), numeric}
#' }
#' @source A subset of the House of Commons speeches for 2010 in the
#' ParlSpeech V2 dataset, which is publicly available at
#' \doi{10.7910/DVN/L4OAKN}.
#' @examples
#' data(uk_immigration)
#' head(uk_immigration)
#' @docType data
#' @usage data("uk_immigration")
#' @name uk_immigration
NULL

#' @title German Bundestag Immigration Debate Data
#'
#' @description A dataset containing speeches and debates from the German Bundestag on the
#' topic of immigration in 2010.
#'
#' @format A data frame (tibble) with 190 rows and 15 variables:
#' \describe{
#'   \item{date}{Date of the speech, Date}
#'   \item{agenda}{Agenda item or subject of the speech, character}
#'   \item{speechnumber}{Running number of the speech within a sitting day;
#'   unique only together with \code{date}, numeric}
#'   \item{speaker}{Name of the person giving the speech, character}
#'   \item{party}{Political party of the speaker; \code{NA} for 5 speeches, character}
#'   \item{party.facts.id}{Party Facts identifier of the speaker's party;
#'   \code{NA} for 5 speeches, numeric}
#'   \item{chair}{Whether the speaker was chairing the session (\code{FALSE} for
#'   every speech in this dataset), logical}
#'   \item{terms}{Number of terms (words) in the speech, numeric}
#'   \item{text}{Text of the speech, character}
#'   \item{parliament}{Parliament identifier (\code{"DE-Bundestag"}), character}
#'   \item{iso3country}{ISO 3166-1 alpha-3 code of the country (\code{"DEU"}), character}
#'   \item{year}{Year when the speech was made (2010), numeric}
#'   \item{agenda_ID}{Identifier of the agenda item, numeric}
#'   \item{migration_dummy}{Indicator for the migration topic (1 for every
#'   speech in this dataset), numeric}
#'   \item{comment_agenda}{Comment on the agenda item (\code{NA} for every speech
#'   in this dataset), logical}
#' }
#' @source A subset of the German Bundestag speeches for 2010 in the
#' ParlSpeech V2 dataset, which is publicly available at
#' \doi{10.7910/DVN/L4OAKN}.
#' @examples
#' data(de_immigration)
#' head(de_immigration)
#' @docType data
#' @usage data("de_immigration")
#' @name de_immigration
NULL


#' @title Training Data from : The Temporal Focus of Campaign Communication (2022 JOP)
#'
#' @description The replication data is sourced from "The Temporal Focus of Campaign
#' Communication," authored by Stefan Müller, and was published in the Journal of Politics in 2022.
#' This study primarily delves into the temporal emphasis of party manifestos. The dataset
#' encompasses 5,858 annotated data entries from the United Kingdom,
#' Ireland, Canada, Australia, New Zealand, and the United States. Its central objective
#' is to compute the percentage of sentences or quasi-sentences referring to the past, present,
#' or future. The \code{class_pro_retro} column groups these into "Prospective" (future) and
#' "Retrospective" (past or present).
#'
#' For 2,158 of the 5,858 entries, \code{sentence_id}, \code{countryname}, \code{party}
#' and \code{date} are missing (\code{NA}).
#'
#' @format A data frame (tibble) with 5,858 rows and 7 variables:
#' \describe{
#'   \item{text}{Text of the sentence or quasi-sentence, character.}
#'   \item{sentence_id}{Sentence identifier; unique where present, \code{NA}
#'   for 2,158 entries, character. Its form varies: about a third of the
#'   identifiers combine the party code, the date and a sentence number (for
#'   example \code{"51320_201505.519"}), and most of the others have the form
#'   \code{"text102.247"}. Use the \code{party} and \code{date} columns rather
#'   than parsing \code{sentence_id}.}
#'   \item{countryname}{Country name; \code{NA} for 2,158 entries, character.}
#'   \item{party}{Numeric party code (Manifesto Project party identifier);
#'   \code{NA} for 2,158 entries.}
#'   \item{date}{Year and month associated with the manifesto, in \code{YYYYMM}
#'   form; \code{NA} for 2,158 entries, character.}
#'   \item{class}{Temporal focus: \code{"Past"}, \code{"Present"} or
#'   \code{"Future"}, character.}
#'   \item{class_pro_retro}{\code{"Prospective"} (future) or
#'   \code{"Retrospective"} (past or present), character.}
#' }
#'
#' @source Data provided by the author
#' and \doi{10.7910/DVN/7NP2XH}
#' @examples
#' data(cc_muller)
#' head(cc_muller)
#' @docType data
#' @usage data("cc_muller")
#' @name cc_muller
NULL


#' @title Training Data from :  Political Hate Speech Detection and Lexicon Building: A Study in Taiwan (IEEE Access 2022)
#'
#' @description This dataset is derived sample from the development set of "Political Hate Speech Detection and Lexicon Building: A Study in Taiwan." It contains 1,000 annotated data entries, of which 926 are labeled as '0' (not hate speech) and 74 as '1' (hate speech).
#'
#' The paper can be accessed at \doi{10.1109/ACCESS.2022.3160712}.
#'
#' @format A data frame (tibble) with 1,000 rows and 2 variables:
#' \describe{
#'   \item{text}{Content of the text, character.}
#'   \item{label}{Label indicating whether the text is hate speech: \code{"1"} for hate speech and \code{"0"} for non-hate speech, character.}
#' }
#'
#' @source Data provided by the authors Chih-Chien Wang, Min-Yuh Day, and Chun-Lian Wu. Available at \doi{10.1109/ACCESS.2022.3160712}.
#' @examples
#' data(hatespeech_zh_tw)
#' head(hatespeech_zh_tw)
#' @docType data
#' @usage data("hatespeech_zh_tw")
#' @name hatespeech_zh_tw
NULL


#' @title Training Data from : When Do Politicians Grandstand? Measuring Message Politics in Committee Hearings (2021 JOP)
#'
#' @description
#' This dataset is from Ju Yeon Park's paper published in the Journal of Politics in 2021,
#' titled "When Do Politicians Grandstand? Measuring Message Politics in Committee Hearings".
#' It contains the "Congressional Hearing Dataset: 105th through 114th Congresses",
#' which is the replication dataset for the paper. The manuscript was accepted for publication
#' in June 2019. Please cite her paper when using the data.
#'
#' @format A data frame with 3,500 rows and 3 variables:
#' \describe{
#'   \item{speech}{Hearing speeches}
#'   \item{sentimentit_score}{grandstanding score.}
#'   \item{rescaled_gs}{Label indicating whether the text is grandstanding speech:
#'   1 for grandstanding speech and 0 for non-grandstanding speech, numeric. This is a rescaled version
#'   of the sentimentit_score (grandstanding scores) from the original released data.}
#'}
#'
#' @source
#' Data provided by the authors Ju Yeon Park and JOP's Dataverse at
#' \doi{10.7910/DVN/GSMBFX/JIHIGH}.
#'
#' @examples
#' data(gs_score)
#' head(gs_score)
#' @docType data
#' @usage data("gs_score")
#' @name gs_score
NULL


#' @title Sampled Grandstanding Text
#'
#' @description A small set of five example statements, each labelled with a
#' type of grandstanding.
#'
#' @format A data frame with 5 rows and 2 variables:
#' \describe{
#'   \item{Type}{Grandstanding type, character}
#'   \item{Statement}{Text of the statement, character}
#'}
#'
#' @examples
#' data(statements)
#' head(statements)
#' @docType data
#' @usage data("statements")
#' @name statements
NULL




