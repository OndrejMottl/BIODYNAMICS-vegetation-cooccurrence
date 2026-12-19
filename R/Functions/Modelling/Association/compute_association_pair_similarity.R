#' @title Compute the Association Similarity and Null of Model Pairs
#' @description
#' Adds to a pair table the similarity of the two association matrices of
#' every comparable pair in one mode, its permutation null, and whether
#' the pair exceeds its null.
#' @param data_pairs
#' A pair table from [build_association_pair_table()], with at least
#' `pair_index`, `record_id_1`, `record_id_2` and `flag_comparable`.
#' @param data_records
#' A data frame with the columns `record_id` (unique) and
#' `mat_residual_correlation` (list of named correlation matrices); every
#' record of `data_pairs` must be present.
#' @param method,min_shared_taxa,n_rarefied_taxa,n_rarefied_subsets
#' Passed to [compute_association_similarity()].
#' @param n_permutations
#' Positive integer, passed to [compute_association_similarity_null()].
#' @param seed
#' Integer. The seed of a pair is `seed + pair_index`. The index is
#' numbered within each group, so the result of a pair does not depend on
#' the records of other groups or on which other pairs are computed.
#' @param verbose
#' Logical. If `TRUE` (default), progress messages are printed to
#' the console via `cli`.
#' @return
#' `data_pairs` with the added columns `method`, `similarity`,
#' `null_mean`, `null_upr_95`, `n_permutations` and `flag_exceeds_null`
#' (`similarity > null_upr_95`). Pairs with `flag_comparable = FALSE` get
#' `NA` in the numeric columns and in `flag_exceeds_null`.
#' @details
#' Pairs are computed with [furrr::future_pmap()], so they run in parallel
#' under a parallel [future::plan()] set by the caller and sequentially
#' otherwise. The results do not depend on the plan, because every pair
#' draws its random numbers from its own seed.
#' @seealso [compute_association_similarity()],
#'   [compute_association_similarity_null()]
#' @examples
#' \dontrun{
#' compute_association_pair_similarity(
#'   data_pairs = data_pairs,
#'   data_records = data_temporal_records,
#'   method = "union_zero"
#' )
#' }
#' @export
compute_association_pair_similarity <- function(
  data_pairs,
  data_records,
  method = base::c("union_zero", "shared", "rarefied"),
  min_shared_taxa = 10L,
  n_rarefied_taxa = NULL,
  n_rarefied_subsets = 100L,
  n_permutations = 999L,
  seed = 1234L,
  verbose = TRUE
) {
  method_selected <-
    base::match.arg(method)

  assertthat::assert_that(
    base::is.data.frame(data_pairs),
    base::is.data.frame(data_records),
    msg = "`data_pairs` and `data_records` must be data frames."
  )

  vec_missing_pair_columns <-
    base::setdiff(
      base::c("pair_index", "record_id_1", "record_id_2", "flag_comparable"),
      base::colnames(data_pairs)
    )

  assertthat::assert_that(
    base::length(vec_missing_pair_columns) == 0L,
    msg = stringr::str_glue(
      "`data_pairs` lacks the columns: ",
      "{stringr::str_c(vec_missing_pair_columns, collapse = ', ')}."
    )
  )

  assertthat::assert_that(
    base::all(
      base::c("record_id", "mat_residual_correlation") %in%
        base::colnames(data_records)
    ),
    msg = stringr::str_c(
      "`data_records` must contain the columns 'record_id' and ",
      "'mat_residual_correlation'."
    )
  )

  assertthat::assert_that(
    base::is.numeric(seed) && base::length(seed) == 1L && !base::is.na(seed),
    msg = "`seed` must be one number."
  )

  list_matrices <-
    data_records |>
    dplyr::select("record_id", "mat_residual_correlation") |>
    tibble::deframe()

  vec_records_missing <-
    base::setdiff(
      base::c(
        dplyr::pull(data_pairs, "record_id_1"),
        dplyr::pull(data_pairs, "record_id_2")
      ),
      base::names(list_matrices)
    )

  if (
    base::length(vec_records_missing) > 0L
  ) {
    cli::cli_abort(
      c(
        "Records of `data_pairs` are missing from `data_records`.",
        "x" = "Missing: {vec_records_missing}."
      )
    )
  }

  n_pairs_comparable <-
    base::sum(dplyr::pull(data_pairs, "flag_comparable"))

  if (
    isTRUE(verbose)
  ) {
    cli::cli_inform(
      c(
        "i" = "Computing the '{method_selected}' similarity and its null for
        {n_pairs_comparable} of {base::nrow(data_pairs)} pairs."
      )
    )
  }

  data_null_empty <-
    tibble::tibble(
      similarity = NA_real_,
      null_mean = NA_real_,
      null_upr_95 = NA_real_,
      n_permutations = NA_integer_
    )

  data_similarity <-
    data_pairs |>
    dplyr::select(
      "pair_index",
      "record_id_1",
      "record_id_2",
      "flag_comparable"
    ) |>
    furrr::future_pmap(
      .f = ~ {
        if (
          !..4
        ) {
          return(data_null_empty)
        }

        mat_correlation_1 <-
          purrr::chuck(list_matrices, ..2)

        mat_correlation_2 <-
          purrr::chuck(list_matrices, ..3)

        seed_pair <- seed + ..1

        value_similarity <-
          compute_association_similarity(
            mat_correlation_1 = mat_correlation_1,
            mat_correlation_2 = mat_correlation_2,
            method = method_selected,
            min_shared_taxa = min_shared_taxa,
            n_rarefied_taxa = n_rarefied_taxa,
            n_rarefied_subsets = n_rarefied_subsets,
            seed = seed_pair
          )

        compute_association_similarity_null(
          mat_correlation_1 = mat_correlation_1,
          mat_correlation_2 = mat_correlation_2,
          method = method_selected,
          min_shared_taxa = min_shared_taxa,
          n_rarefied_taxa = n_rarefied_taxa,
          n_rarefied_subsets = n_rarefied_subsets,
          n_permutations = n_permutations,
          seed = seed_pair
        ) |>
          dplyr::mutate(similarity = value_similarity, .before = 1L)
      },
      .options = furrr::furrr_options(seed = NULL)
    ) |>
    purrr::list_rbind()

  res <-
    data_pairs |>
    dplyr::mutate(
      method = method_selected,
      similarity = dplyr::pull(data_similarity, "similarity"),
      null_mean = dplyr::pull(data_similarity, "null_mean"),
      null_upr_95 = dplyr::pull(data_similarity, "null_upr_95"),
      n_permutations = dplyr::pull(data_similarity, "n_permutations"),
      flag_exceeds_null = .data[["similarity"]] > .data[["null_upr_95"]]
    )

  return(res)
}
