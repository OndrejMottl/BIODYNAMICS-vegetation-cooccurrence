#' @title Compute the Similarity of Taxon-Subset Refits to the Full Fits
#' @description
#' For every taxon-subset refit of a model, computes its association
#' similarity to every seed replicate of the full model on the taxa the
#' subset kept, and the similarity of every two seed replicates on the
#' same taxa (the ceiling the subset is compared with).
#' @param data_records
#' A data frame of replicate records with `record_id`, `source_model_id`,
#' `replicate_type` (`"seed"` and `"taxon_subset"` are used, other types
#' are ignored), `subset_fraction`, `vec_taxon_names` and
#' `mat_residual_correlation` (list columns).
#' @param vec_methods
#' Character vector of similarity modes of
#' [compute_association_similarity()]: `"union_zero"`, `"shared"` or both.
#' @param min_shared_taxa
#' Positive integer passed to [compute_association_similarity()].
#' @return
#' A tibble with one row per comparison and method and the columns
#' `source_model_id`, `subset_record_id`, `subset_fraction`,
#' `n_retained_taxa`, `comparison_type` (`"subset_vs_seed"` or
#' `"seed_vs_seed_retained"`), `record_id_1`, `record_id_2`, `method` and
#' `similarity`. For `"subset_vs_seed"`, `record_id_1` is the subset refit;
#' for `"seed_vs_seed_retained"` both are seed replicates. The tibble has
#' no rows when there is no subset refit.
#' @details
#' The seed-replicate matrices are restricted to the retained taxa before
#' every comparison, so the subset refit and its ceiling are measured on
#' exactly the same taxon pairs. On identical taxa, `"union_zero"` is the
#' Pearson and `"shared"` the Spearman correlation of the off-diagonal
#' elements. The rarefied mode is not offered, because it would draw a
#' second subset from the subset. The function computes no permutation
#' null: the comparisons are between fits of the same data.
#' @seealso [compute_association_similarity()],
#'   [summarise_association_matrix_size_effect()]
#' @examples
#' \dontrun{
#' compute_association_subset_similarity(
#'   data_records = data_association_replicate_records,
#'   vec_methods = c("union_zero", "shared"),
#'   min_shared_taxa = 10L
#' )
#' }
#' @export
compute_association_subset_similarity <- function(
  data_records,
  vec_methods = base::c("union_zero", "shared"),
  min_shared_taxa = 10L
) {
  vec_required_columns <-
    base::c(
      "record_id",
      "source_model_id",
      "replicate_type",
      "subset_fraction",
      "vec_taxon_names",
      "mat_residual_correlation"
    )

  assertthat::assert_that(
    base::is.data.frame(data_records) &&
      base::all(vec_required_columns %in% base::names(data_records)),
    msg = stringr::str_c(
      "`data_records` must be a data frame with the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::is.character(vec_methods) &&
      base::length(vec_methods) > 0L &&
      base::all(vec_methods %in% base::c("union_zero", "shared")),
    msg = "`vec_methods` must name 'union_zero', 'shared' or both."
  )

  data_empty <-
    tibble::tibble(
      source_model_id = base::character(),
      subset_record_id = base::character(),
      subset_fraction = base::numeric(),
      n_retained_taxa = base::integer(),
      comparison_type = base::character(),
      record_id_1 = base::character(),
      record_id_2 = base::character(),
      method = base::character(),
      similarity = base::numeric()
    )

  data_subsets <-
    data_records |>
    dplyr::filter(.data[["replicate_type"]] == "taxon_subset")

  if (
    base::nrow(data_subsets) == 0L
  ) {
    return(data_empty)
  }

  data_seeds <-
    data_records |>
    dplyr::filter(.data[["replicate_type"]] == "seed")

  # Every comparison: each subset refit against each seed replicate of its
  #   model, and each two seed replicates of that model on the retained
  #   taxa of the subset.
  data_comparisons <-
    data_subsets |>
    base::split(f = base::seq_len(base::nrow(data_subsets))) |>
    purrr::map(
      .f = ~ {
        sel_source_model_id <-
          dplyr::pull(.x, "source_model_id")

        vec_seed_record_ids <-
          data_seeds |>
          dplyr::filter(
            .data[["source_model_id"]] == .env[["sel_source_model_id"]]
          ) |>
          dplyr::pull("record_id") |>
          base::sort(method = "radix")

        data_subset_vs_seed <-
          tibble::tibble(
            comparison_type = "subset_vs_seed",
            record_id_1 = dplyr::pull(.x, "record_id"),
            record_id_2 = vec_seed_record_ids
          )

        data_seed_vs_seed <-
          if (
            base::length(vec_seed_record_ids) >= 2L
          ) {
            utils::combn(x = vec_seed_record_ids, m = 2L) |>
              base::t() |>
              tibble::as_tibble(
                .name_repair = ~ base::c("record_id_1", "record_id_2")
              ) |>
              dplyr::mutate(
                comparison_type = "seed_vs_seed_retained",
                .before = 1L
              )
          } else {
            NULL
          }

        dplyr::bind_rows(data_subset_vs_seed, data_seed_vs_seed) |>
          dplyr::mutate(
            source_model_id = sel_source_model_id,
            subset_record_id = dplyr::pull(.x, "record_id"),
            subset_fraction = dplyr::pull(.x, "subset_fraction"),
            vec_taxa_retained = .x[["vec_taxon_names"]],
            .before = 1L
          )
      }
    ) |>
    purrr::list_rbind()

  list_matrices <-
    rlang::set_names(
      x = data_records[["mat_residual_correlation"]],
      nm = dplyr::pull(data_records, "record_id")
    )

  res <-
    tidyr::expand_grid(data_comparisons, method = vec_methods) |>
    dplyr::mutate(
      n_retained_taxa = base::lengths(.data[["vec_taxa_retained"]]),
      similarity = purrr::pmap_dbl(
        .l = base::list(
          .data[["record_id_1"]],
          .data[["record_id_2"]],
          .data[["vec_taxa_retained"]],
          .data[["method"]]
        ),
        .f = ~ compute_association_similarity(
          mat_correlation_1 = list_matrices[[..1]][..3, ..3, drop = FALSE],
          mat_correlation_2 = list_matrices[[..2]][..3, ..3, drop = FALSE],
          method = ..4,
          min_shared_taxa = min_shared_taxa
        )
      )
    ) |>
    dplyr::select(dplyr::all_of(base::names(data_empty)))

  return(res)
}
