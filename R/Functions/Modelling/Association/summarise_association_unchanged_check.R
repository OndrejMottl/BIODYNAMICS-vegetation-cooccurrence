#' @title Summarise the False Change Found in Unchanged Associations
#' @description
#' Computes the measures of change of every invented data set, their mean
#' with a t interval per continent, and whether the false change stays
#' within the limits.
#' @param data_records
#' Refit records of [fit_association_site_group_model()] with the columns
#' `continent_id`, `data_set`, `site_group`, `age`,
#' `mat_residual_correlation` and `vec_n_minority`.
#' @param lag_retained,min_lag,age_boundary
#' Passed to [compute_association_change_measures()].
#' @param max_false_speed
#' Positive number. The largest acceptable mean false speed per kyr.
#' @param min_false_retained
#' Number. The smallest acceptable mean retained similarity.
#' @param min_n_minority
#' Passed to [build_association_slice_matrix()] (default 5).
#' @return
#' A list with `data_sets` (one row per continent, data set and measure)
#' and `summary` (one row per continent and measure: `n_data_sets`,
#' `estimate`, `lwr_95`, `upr_95` and `flag_passed`, which is `NA` for
#' measures without a limit).
#' @details
#' The true speed is 0 and the true retained similarity is 1. The speed
#' passes when its mean is at most `max_false_speed`.
#' @seealso [build_association_unchanged_communities()]
#' @examples
#' \dontrun{
#' summarise_association_unchanged_check(
#'   data_records = data_records,
#'   lag_retained = 5000,
#'   min_lag = 2000,
#'   age_boundary = 6000,
#'   max_false_speed = 0.005,
#'   min_false_retained = 0.97
#' )
#' }
#' @export
summarise_association_unchanged_check <- function(
  data_records,
  lag_retained,
  min_lag,
  age_boundary,
  max_false_speed,
  min_false_retained,
  min_n_minority = 5
) {
  vec_required_columns <-
    base::c(
      "continent_id",
      "data_set",
      "site_group",
      "age",
      "mat_residual_correlation",
      "vec_n_minority"
    )

  assertthat::assert_that(
    base::is.data.frame(data_records) &&
      base::all(vec_required_columns %in% base::names(data_records)),
    msg = stringr::str_c(
      "`data_records` must hold the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    assertthat::is.number(max_false_speed) && max_false_speed > 0,
    assertthat::is.number(min_false_retained),
    msg = "The limits must be single numbers."
  )

  vec_ages <-
    base::sort(base::unique(dplyr::pull(data_records, "age")))

  data_sets <-
    data_records |>
    tidyr::nest(
      data_slices = -base::c("continent_id", "data_set", "site_group")
    ) |>
    dplyr::arrange(
      .data[["continent_id"]],
      .data[["data_set"]],
      .data[["site_group"]]
    ) |>
    dplyr::summarise(
      list_groups = base::list(.data[["data_slices"]]),
      .by = base::c("continent_id", "data_set")
    ) |>
    dplyr::mutate(
      data_measures = .data[["list_groups"]] |>
        purrr::map(
          .f = ~ {
            vec_taxon_names <-
              .x |>
              purrr::map(
                .f = ~ dplyr::pull(.x, "vec_n_minority") |>
                  purrr::map(.f = base::names)
              ) |>
              base::unlist() |>
              base::unique() |>
              base::sort(method = "radix")

            list_matrices <-
              .x |>
              purrr::map(
                .f = ~ build_association_slice_matrix(
                  data_records = .x,
                  vec_taxon_names = vec_taxon_names,
                  min_n_minority = min_n_minority
                )
              )

            compute_association_change_measures(
              mat_similarity = compute_association_slice_similarity(
                list_group_1 = list_matrices[1L],
                list_group_2 = list_matrices[2L]
              ),
              vec_ages = vec_ages,
              lag_retained = lag_retained,
              min_lag = min_lag,
              age_boundary = age_boundary
            ) |>
              tibble::enframe(name = "measure", value = "estimate")
          }
        )
    ) |>
    dplyr::select("continent_id", "data_set", "data_measures") |>
    tidyr::unnest("data_measures")

  data_summary <-
    data_sets |>
    dplyr::summarise(
      n_data_sets = dplyr::n(),
      estimate_mean = base::mean(.data[["estimate"]]),
      half_width = stats::qt(p = 0.975, df = dplyr::n() - 1) *
        stats::sd(.data[["estimate"]]) /
        base::sqrt(dplyr::n()),
      .by = base::c("continent_id", "measure")
    ) |>
    dplyr::mutate(
      lwr_95 = .data[["estimate_mean"]] - .data[["half_width"]],
      upr_95 = .data[["estimate_mean"]] + .data[["half_width"]],
      flag_passed = dplyr::case_when(
        .data[["measure"]] == "speed" ~
          .data[["estimate_mean"]] <= max_false_speed,
        .data[["measure"]] == "similarity_retained" ~
          .data[["estimate_mean"]] >= min_false_retained,
        .default = NA
      )
    ) |>
    dplyr::select(
      "continent_id",
      "measure",
      "n_data_sets",
      estimate = "estimate_mean",
      "lwr_95",
      "upr_95",
      "flag_passed"
    )

  res <-
    base::list(
      data_sets = data_sets,
      summary = data_summary
    )

  return(res)
}
