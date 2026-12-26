#' @title Compute Ceiling-Corrected Similarities With Ridge Slices
#' @description
#' Applies the correction for attenuation to slice pairs of which some
#' slices are represented by a ridge refit. Slices without a covariance
#' penalty and ridge slices keep separate reproducibility ceilings: the
#' reproducibility of a matrix depends on the penalty, so a ceiling is
#' never interpolated from one kind of slice to the other.
#' @param data_pairs
#' A data frame of slice pairs with `continent_id`, `method`, `age_1`,
#' `age_2`, `n_sites_1`, `n_sites_2`, `lambda_cov_1`, `lambda_cov_2` and
#' `similarity`. A slice with `lambda_cov` above 0 is a ridge slice.
#' @param data_ceiling_unpenalised
#' A data frame of ceilings measured on slices without a covariance
#' penalty, with `continent_id`, `method`, `age` and `ceiling`; at least
#' one slice per `continent_id` and `method` with a pair of two such
#' slices.
#' @param data_ceiling_ridge
#' A data frame of ceilings measured on ridge refits, with the same
#' columns. Every ridge slice of `data_pairs` needs a ceiling of its own.
#' @param verbose
#' Logical. Passed to [compute_association_ceiling_correction()]. If
#' `TRUE` (default), it warns about ceilings that are left out.
#' @return
#' `data_pairs`, in the same row order, with the columns added by
#' [compute_association_ceiling_correction()]: `ceiling_1`, `ceiling_2`,
#' `ceiling_source_1`, `ceiling_source_2` and `similarity_corrected`
#' (`similarity / sqrt(ceiling_1 * ceiling_2)`). The source of a ridge
#' slice is always `"measured"`.
#' @details
#' The ceilings of the slices without a covariance penalty are resolved
#' by [compute_association_ceiling_correction()] on the pairs of two such
#' slices: measured, interpolated in log(site count) or held constant. A
#' pair of two such slices is therefore corrected exactly as in a set
#' without ridge slices. The function stops when a slice has no ceiling:
#' a ridge slice that was not measured, or a slice without a covariance
#' penalty that is in no pair with another one.
#' @seealso [compute_association_ceiling_correction()]
#' @examples
#' \dontrun{
#' compute_association_ridge_ceiling_correction(
#'   data_pairs = data_temporal_pairs,
#'   data_ceiling_unpenalised = data_ceiling_unpenalised,
#'   data_ceiling_ridge = data_ceiling_ridge
#' )
#' }
#' @export
compute_association_ridge_ceiling_correction <- function(
  data_pairs,
  data_ceiling_unpenalised,
  data_ceiling_ridge,
  verbose = TRUE
) {
  vec_pair_columns <-
    base::c(
      "continent_id",
      "method",
      "age_1",
      "age_2",
      "n_sites_1",
      "n_sites_2",
      "lambda_cov_1",
      "lambda_cov_2",
      "similarity"
    )

  assertthat::assert_that(
    base::is.data.frame(data_pairs) &&
      base::all(vec_pair_columns %in% base::names(data_pairs)),
    msg = stringr::str_c(
      "`data_pairs` must hold the columns ",
      stringr::str_c(vec_pair_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    !base::anyNA(dplyr::pull(data_pairs, "lambda_cov_1")),
    !base::anyNA(dplyr::pull(data_pairs, "lambda_cov_2")),
    msg = "`lambda_cov_1` and `lambda_cov_2` must not be missing."
  )

  vec_ceiling_columns <-
    base::c("continent_id", "method", "age", "ceiling")

  assertthat::assert_that(
    base::is.data.frame(data_ceiling_unpenalised) &&
      base::all(
        vec_ceiling_columns %in% base::names(data_ceiling_unpenalised)
      ),
    msg = stringr::str_c(
      "`data_ceiling_unpenalised` must hold `continent_id`, `method`, ",
      "`age` and `ceiling`."
    )
  )

  assertthat::assert_that(
    base::is.data.frame(data_ceiling_ridge) &&
      base::all(vec_ceiling_columns %in% base::names(data_ceiling_ridge)),
    msg = stringr::str_c(
      "`data_ceiling_ridge` must hold `continent_id`, `method`, `age` ",
      "and `ceiling`."
    )
  )

  assertthat::assert_that(
    assertthat::is.flag(verbose) && !base::is.na(verbose),
    msg = "`verbose` must be TRUE or FALSE."
  )

  data_pairs_unpenalised <-
    data_pairs |>
    dplyr::filter(
      .data[["lambda_cov_1"]] == 0,
      .data[["lambda_cov_2"]] == 0
    )

  # Without such a pair there is nothing to interpolate, and the table of
  #   resolved ceilings stays empty.
  data_corrected_unpenalised <-
    if (
      base::nrow(data_pairs_unpenalised) > 0L
    ) {
      compute_association_ceiling_correction(
        data_pairs = data_pairs_unpenalised,
        data_ceiling_slices = data_ceiling_unpenalised,
        verbose = verbose
      )
    } else {
      dplyr::mutate(
        data_pairs_unpenalised,
        ceiling_1 = base::numeric(),
        ceiling_2 = base::numeric(),
        ceiling_source_1 = base::character(),
        ceiling_source_2 = base::character()
      )
    }

  # One ceiling per slice: resolved among the slices without a penalty,
  #   or measured on the ridge refit itself.
  data_ceiling_lookup <-
    dplyr::bind_rows(
      dplyr::select(
        data_corrected_unpenalised,
        "continent_id",
        "method",
        age = "age_1",
        ceiling = "ceiling_1",
        ceiling_source = "ceiling_source_1"
      ),
      dplyr::select(
        data_corrected_unpenalised,
        "continent_id",
        "method",
        age = "age_2",
        ceiling = "ceiling_2",
        ceiling_source = "ceiling_source_2"
      )
    ) |>
    dplyr::distinct() |>
    dplyr::mutate(flag_ridge = FALSE) |>
    dplyr::bind_rows(
      data_ceiling_ridge |>
        dplyr::select(dplyr::all_of(vec_ceiling_columns)) |>
        dplyr::filter(!base::is.na(.data[["ceiling"]])) |>
        dplyr::mutate(
          ceiling_source = "measured",
          flag_ridge = TRUE
        )
    )

  data_joined <-
    data_pairs |>
    dplyr::mutate(
      flag_ridge_1 = .data[["lambda_cov_1"]] > 0,
      flag_ridge_2 = .data[["lambda_cov_2"]] > 0
    ) |>
    dplyr::left_join(
      dplyr::rename(
        data_ceiling_lookup,
        ceiling_1 = "ceiling",
        ceiling_source_1 = "ceiling_source"
      ),
      by = dplyr::join_by(
        "continent_id",
        "method",
        "age_1" == "age",
        "flag_ridge_1" == "flag_ridge"
      ),
      relationship = "many-to-one"
    ) |>
    dplyr::left_join(
      dplyr::rename(
        data_ceiling_lookup,
        ceiling_2 = "ceiling",
        ceiling_source_2 = "ceiling_source"
      ),
      by = dplyr::join_by(
        "continent_id",
        "method",
        "age_2" == "age",
        "flag_ridge_2" == "flag_ridge"
      ),
      relationship = "many-to-one"
    )

  vec_slices_missing <-
    dplyr::bind_rows(
      data_joined |>
        dplyr::filter(base::is.na(.data[["ceiling_1"]])) |>
        dplyr::select("continent_id", "method", age = "age_1"),
      data_joined |>
        dplyr::filter(base::is.na(.data[["ceiling_2"]])) |>
        dplyr::select("continent_id", "method", age = "age_2")
    ) |>
    dplyr::distinct() |>
    tidyr::unite(col = "slice", sep = " / ") |>
    dplyr::pull("slice")

  if (
    base::length(vec_slices_missing) > 0L
  ) {
    cli::cli_abort(
      c(
        "{base::length(vec_slices_missing)} slice{?s} without a ceiling.",
        "x" = "{vec_slices_missing}",
        "i" = "A ridge slice needs a measured ceiling; a slice without a
        covariance penalty needs a pair with another such slice."
      )
    )
  }

  res <-
    data_joined |>
    dplyr::mutate(
      similarity_corrected = .data[["similarity"]] /
        base::sqrt(.data[["ceiling_1"]] * .data[["ceiling_2"]])
    ) |>
    dplyr::select(-"flag_ridge_1", -"flag_ridge_2")

  return(res)
}
