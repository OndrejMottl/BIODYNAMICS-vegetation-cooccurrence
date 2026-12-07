#' @title Diagnose Whether the Latest Functional-Type Reference Is Viable
#' @description
#' Checks whether the latest saved functional-type classification of a
#' spatial unit still yields enough functional types after the community
#' filter chain. The result tells the pipeline whether it can reuse the
#' reference or must build a new classification.
#' @param data_community_classified
#' A data frame of community records classified to genus, with columns
#' `dataset_name`, `taxon`, `age` and `value`.
#' @param continent_id
#' A single string naming the spatial unit; the reference files are named
#' `data_functional_type_classification_<continent_id>_<date>__<hash>__.qs`.
#' @param minimum_proportion
#' Minimum proportion of a record, passed to
#' `filter_community_by_minimum_proportion()`.
#' @param minimum_core_count
#' Minimum number of datasets, passed to
#' `filter_community_by_minimum_core_count()`.
#' @param minimum_sample_count
#' Minimum number of samples, passed to
#' `filter_community_by_minimum_sample_count()`.
#' @param maximum_taxon_count
#' Maximum number of taxa kept, passed to
#' `select_top_taxa_by_group_occurrence()`.
#' @param minimum_taxon_count
#' Minimum number of functional types the filtered reference must keep to
#' be viable.
#' @param dir_reference
#' Folder holding the saved functional-type classifications. Defaults to
#' `Data/Processed/Traits`.
#' @return
#' A one-row tibble with `reference_available`, `reference_path`,
#' `taxon_count_after_filters`, `minimum_taxon_count`, `viable` and
#' `error_message`.
#' @details
#' When no reference file exists, `reference_available` and `viable` are
#' `FALSE`. When classifying or filtering with the reference fails, the
#' reference is not viable and `error_message` holds the condition message,
#' so the pipeline builds a new classification instead of stopping.
#' @seealso [classify_to_functional_type()],
#' [filter_community_by_minimum_proportion()]
#' @export
diagnose_functional_type_reference_viability <- function(
    data_community_classified,
    continent_id,
    minimum_proportion,
    minimum_core_count,
    minimum_sample_count,
    maximum_taxon_count,
    minimum_taxon_count,
    dir_reference = here::here("Data/Processed/Traits")) {
  assertthat::assert_that(
    base::is.data.frame(data_community_classified),
    msg = "data_community_classified must be a data frame."
  )
  assertthat::assert_that(
    assertthat::is.string(continent_id),
    msg = "continent_id must be a single string."
  )
  assertthat::assert_that(
    assertthat::is.string(dir_reference),
    base::dir.exists(dir_reference),
    msg = "dir_reference must be an existing folder."
  )

  latest_file_name <-
    RUtilpol::get_latest_file_name(
      file_name = stringr::str_glue(
        "data_functional_type_classification_{continent_id}"
      ),
      dir = dir_reference,
      verbose = FALSE
    )

  if (
    base::is.na(latest_file_name)
  ) {
    res <-
      tibble::tibble(
        reference_available = FALSE,
        reference_path = NA_character_,
        taxon_count_after_filters = NA_integer_,
        minimum_taxon_count = minimum_taxon_count,
        viable = FALSE,
        error_message = NA_character_
      )

    return(res)
  }

  reference_path <-
    base::file.path(dir_reference, latest_file_name)

  # A failed classification or filter makes the reference unusable; the
  #   condition is kept so the pipeline can report why
  data_reference_filtered <-
    base::tryCatch(
      classify_to_functional_type(
        data_source = data_community_classified,
        data_functional_type_classification = qs2::qs_read(reference_path)
      ) |>
        filter_community_by_minimum_proportion(
          minimum_proportion = minimum_proportion
        ) |>
        filter_community_by_minimum_core_count(
          minimum_core_count = minimum_core_count
        ) |>
        filter_community_by_minimum_sample_count(
          minimum_sample_count = minimum_sample_count
        ) |>
        select_top_taxa_by_group_occurrence(
          maximum_taxon_count = maximum_taxon_count
        ),
      error = function(condition) condition
    )

  if (
    base::inherits(data_reference_filtered, "error")
  ) {
    res <-
      tibble::tibble(
        reference_available = TRUE,
        reference_path = reference_path,
        taxon_count_after_filters = 0L,
        minimum_taxon_count = minimum_taxon_count,
        viable = FALSE,
        error_message = base::conditionMessage(data_reference_filtered)
      )

    return(res)
  }

  taxon_count_after_filters <-
    data_reference_filtered |>
    dplyr::pull("taxon") |>
    base::unique() |>
    base::length()

  res <-
    tibble::tibble(
      reference_available = TRUE,
      reference_path = reference_path,
      taxon_count_after_filters = taxon_count_after_filters,
      minimum_taxon_count = minimum_taxon_count,
      viable = taxon_count_after_filters >= minimum_taxon_count,
      error_message = NA_character_
    )

  return(res)
}
