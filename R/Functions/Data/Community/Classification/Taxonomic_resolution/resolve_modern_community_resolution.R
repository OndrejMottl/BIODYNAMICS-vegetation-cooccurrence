#' @title Resolve Modern Community Records to a Model Resolution
#' @description
#' Routes modern community records to the classifier of one model
#' resolution. Taxonomic resolutions ("genus", "family") are classified
#' from the Plantae records with their original taxon names; the modern
#' functional-type resolution ("ft_modern") is classified from the
#' genus-level records.
#' @param resolution_id
#' A character string: "ft_modern" or a taxonomic rank accepted by
#' `classify_taxonomic_resolution()`, typically "genus" or "family".
#' @param data_community_plantae
#' A data frame of Plantae community records with their original taxon
#' names (target `data_community_plantae`).
#' @param data_community_classified
#' A data frame of community records classified to genus (target
#' `data_community_classified`). Used only for "ft_modern".
#' @param data_combined_classification_table
#' A data frame mapping original taxon names (`sel_name`) to ranks.
#' @param file_functional_type_classification_modern
#' Path to the `.qs` file with the modern functional-type
#' classification. Read only for "ft_modern".
#' @return
#' A data frame of community records at the requested resolution.
#' @details
#' The classification table maps original taxon names only. Classifying
#' genus-level records a second time would therefore drop every genus
#' whose name never occurs as an original name, so taxonomic resolutions
#' start from `data_community_plantae`. At genus resolution the result
#' equals `data_community_classified`.
#'
#' The body calls only the two classifiers, because
#' `is_sjsdm_cv_preparation_mapping_current()` re-evaluates this function
#' on cached targets and accepts only those calls.
#' @seealso [classify_taxonomic_resolution()],
#' [classify_to_functional_type()],
#' [is_sjsdm_cv_preparation_mapping_current()]
#' @export
resolve_modern_community_resolution <- function(
    resolution_id,
    data_community_plantae,
    data_community_classified,
    data_combined_classification_table,
    file_functional_type_classification_modern) {
  if (
    resolution_id == "ft_modern"
  ) {
    res <-
      classify_to_functional_type(
        data_source = data_community_classified,
        data_functional_type_classification = qs2::qs_read(
          file_functional_type_classification_modern
        )
      )
  } else {
    res <-
      classify_taxonomic_resolution(
        data_source = data_community_plantae,
        data_classification_table = data_combined_classification_table,
        vec_taxonomic_resolution = resolution_id
      )
  }

  return(res)
}
