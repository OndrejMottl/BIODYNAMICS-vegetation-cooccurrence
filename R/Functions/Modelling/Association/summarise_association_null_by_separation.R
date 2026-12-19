#' @title Summarise Association Similarity and Its Null by Separation Bin
#' @description
#' Bins model pairs by separation and reports, per bin, the mean
#' similarity, the mean permutation null (mean and 97.5th percentile) and
#' the fraction of pairs that exceed their own null.
#' @param data_pairs
#' A data frame with the columns `separation`, `similarity`, `null_mean`,
#' `null_upr_95`, `flag_exceeds_null` and every column in
#' `vec_group_columns`. Rows with a missing similarity are ignored.
#' @param vec_separation_breaks
#' Strictly increasing numeric vector of at least two bin limits. Bins are
#' closed on the left and open on the right; pairs outside the limits are
#' left out.
#' @param vec_group_columns
#' Character vector of column names to summarise by (may be empty).
#' @return
#' A tibble with one row per group and bin that holds at least one pair:
#' the group columns, `separation_lower`, `separation_upper`,
#' `separation_mid`, `n_pairs`, `n_exceeding`, `fraction_exceeding`,
#' `similarity_mean`, `null_mean` and `null_upr_95` (both means over the
#' pairs of the bin).
#' @seealso [compute_association_pair_similarity()]
#' @examples
#' \dontrun{
#' summarise_association_null_by_separation(
#'   data_pairs = data_pairs_union_zero,
#'   vec_separation_breaks = base::seq(0, 20000, by = 1000),
#'   vec_group_columns = "continent_id"
#' )
#' }
#' @export
summarise_association_null_by_separation <- function(
  data_pairs,
  vec_separation_breaks,
  vec_group_columns = base::character()
) {
  assertthat::assert_that(
    base::is.data.frame(data_pairs),
    msg = "`data_pairs` must be a data frame."
  )

  assertthat::assert_that(
    base::is.character(vec_group_columns),
    msg = "`vec_group_columns` must be a character vector."
  )

  vec_missing_columns <-
    base::setdiff(
      base::c(
        "separation",
        "similarity",
        "null_mean",
        "null_upr_95",
        "flag_exceeds_null",
        vec_group_columns
      ),
      base::colnames(data_pairs)
    )

  assertthat::assert_that(
    base::length(vec_missing_columns) == 0L,
    msg = stringr::str_glue(
      "`data_pairs` lacks the columns: ",
      "{stringr::str_c(vec_missing_columns, collapse = ', ')}."
    )
  )

  assertthat::assert_that(
    base::is.numeric(vec_separation_breaks) &&
      base::length(vec_separation_breaks) >= 2L &&
      !base::anyNA(vec_separation_breaks) &&
      base::all(base::diff(vec_separation_breaks) > 0),
    msg = stringr::str_c(
      "`vec_separation_breaks` must be at least two strictly increasing ",
      "numbers."
    )
  )

  n_breaks <-
    base::length(vec_separation_breaks)

  res <-
    data_pairs |>
    dplyr::filter(!base::is.na(.data[["similarity"]])) |>
    dplyr::mutate(
      bin_index = base::findInterval(
        x = .data[["separation"]],
        vec = vec_separation_breaks
      )
    ) |>
    dplyr::filter(
      .data[["bin_index"]] >= 1L,
      .data[["bin_index"]] < n_breaks
    ) |>
    dplyr::summarise(
      n_pairs = dplyr::n(),
      n_exceeding = base::sum(.data[["flag_exceeds_null"]]),
      similarity_mean = base::mean(.data[["similarity"]]),
      null_mean = base::mean(.data[["null_mean"]]),
      null_upr_95 = base::mean(.data[["null_upr_95"]]),
      .by = dplyr::all_of(base::c(vec_group_columns, "bin_index"))
    ) |>
    dplyr::mutate(
      separation_lower = vec_separation_breaks[.data[["bin_index"]]],
      separation_upper = vec_separation_breaks[.data[["bin_index"]] + 1L],
      separation_mid = (.data[["separation_lower"]] +
        .data[["separation_upper"]]) / 2,
      fraction_exceeding = .data[["n_exceeding"]] / .data[["n_pairs"]]
    ) |>
    dplyr::arrange(
      dplyr::across(dplyr::all_of(vec_group_columns)),
      .data[["bin_index"]]
    ) |>
    dplyr::select(
      dplyr::all_of(vec_group_columns),
      "separation_lower",
      "separation_upper",
      "separation_mid",
      "n_pairs",
      "n_exceeding",
      "fraction_exceeding",
      "similarity_mean",
      "null_mean",
      "null_upr_95"
    )

  return(res)
}
