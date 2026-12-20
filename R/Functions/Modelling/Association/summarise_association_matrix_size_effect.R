#' @title Summarise Whether Association Estimates Depend on Matrix Size
#' @description
#' Compares, per model, subset fraction and method, the similarity of the
#' taxon-subset refits to the full seed replicates with the ceiling of the
#' seed replicates on the same retained taxa, and applies the matrix-size
#' rule frozen before the replicate refits were run.
#' @param data_subset_similarity
#' A data frame from [compute_association_subset_similarity()].
#' @param tolerance
#' Positive number. The estimator counts as independent of matrix size
#' when the subset similarity lies at most `tolerance` below the ceiling.
#' Default `0.05`.
#' @return
#' A tibble with one row per `source_model_id`, `subset_fraction` and
#' `method` and the columns `n_subset_fits`, `n_retained_taxa_min`,
#' `subset_similarity_median` (median over every subset refit and seed
#' replicate), `ceiling_retained_median` (median over every two seed
#' replicates on the retained taxa of every subset), `difference_from_ceiling`
#' (subset minus ceiling) and `flag_within_tolerance`.
#' @details
#' Under the frozen rule, a difference more than `tolerance` below the
#' ceiling makes log(minimum taxa of the pair) a mandatory covariate on
#' every axis, and restricts the nested-extent and fossil-modern tests to
#' pairs within a factor of 2 in taxon number (or to the subset-corrected
#' similarity).
#' @seealso [compute_association_subset_similarity()]
#' @examples
#' \dontrun{
#' summarise_association_matrix_size_effect(
#'   data_subset_similarity = data_association_subset_similarity
#' )
#' }
#' @export
summarise_association_matrix_size_effect <- function(
  data_subset_similarity,
  tolerance = 0.05
) {
  vec_required_columns <-
    base::c(
      "source_model_id",
      "subset_record_id",
      "subset_fraction",
      "n_retained_taxa",
      "comparison_type",
      "method",
      "similarity"
    )

  assertthat::assert_that(
    base::is.data.frame(data_subset_similarity) &&
      base::all(vec_required_columns %in% base::names(data_subset_similarity)),
    msg = stringr::str_c(
      "`data_subset_similarity` must hold the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::is.numeric(tolerance) &&
      base::length(tolerance) == 1L &&
      !base::is.na(tolerance) &&
      tolerance > 0,
    msg = "`tolerance` must be one positive number."
  )

  res <-
    data_subset_similarity |>
    dplyr::summarise(
      n_subset_fits = dplyr::n_distinct(.data[["subset_record_id"]]),
      n_retained_taxa_min = base::min(.data[["n_retained_taxa"]]),
      subset_similarity_median = stats::median(
        .data[["similarity"]][
          .data[["comparison_type"]] == "subset_vs_seed"
        ],
        na.rm = TRUE
      ),
      ceiling_retained_median = stats::median(
        .data[["similarity"]][
          .data[["comparison_type"]] == "seed_vs_seed_retained"
        ],
        na.rm = TRUE
      ),
      .by = dplyr::all_of(
        base::c("source_model_id", "subset_fraction", "method")
      )
    ) |>
    dplyr::mutate(
      n_subset_fits = base::as.integer(.data[["n_subset_fits"]]),
      difference_from_ceiling = .data[["subset_similarity_median"]] -
        .data[["ceiling_retained_median"]],
      # A small allowance keeps a difference of exactly `tolerance` inside
      #   the rule despite floating-point rounding.
      flag_within_tolerance = .data[["difference_from_ceiling"]] >=
        -tolerance - 1e-12
    ) |>
    dplyr::arrange(
      .data[["source_model_id"]],
      .data[["method"]],
      .data[["subset_fraction"]]
    )

  return(res)
}
