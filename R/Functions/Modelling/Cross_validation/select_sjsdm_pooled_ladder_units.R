#' @title Select the Units That Decide a Pooled Penalty
#' @description
#' Keeps the units with few sites, so that a unit with too little data for
#' its own cross-validation borrows from units like itself.
#' @param data_unit_sites
#' Table with `source_id` and `n_sites`, one row per unit.
#' @param n_sites_max
#' Units need fewer sites than this value.
#' @param n_units_min
#' If fewer units qualify, the `n_units_min` units with the fewest sites
#' are used instead.
#' @return
#' Character vector of unit identifiers.
#' @examples
#' select_sjsdm_pooled_ladder_units(
#'   data_unit_sites = tibble::tibble(
#'     source_id = c("a", "b", "c", "d"),
#'     n_sites = c(40, 90, 150, 600)
#'   ),
#'   n_sites_max = 200
#' )
#' @seealso [build_sjsdm_ladder_tier_artifacts()]
#' @export
select_sjsdm_pooled_ladder_units <- function(
  data_unit_sites,
  n_sites_max = 200,
  n_units_min = 3L
) {
  assertthat::assert_that(
    base::is.data.frame(data_unit_sites) &&
      base::all(
        base::c("source_id", "n_sites") %in%
          base::colnames(data_unit_sites)
      ) &&
      !base::any(base::duplicated(data_unit_sites[["source_id"]])),
    msg = "`data_unit_sites` must hold one row per unit."
  )

  assertthat::assert_that(
    assertthat::is.number(n_sites_max),
    assertthat::is.count(n_units_min),
    msg = "The limits must be single positive numbers."
  )

  data_few_sites <-
    data_unit_sites |>
    dplyr::filter(.data[["n_sites"]] < .env[["n_sites_max"]])

  data_selected <-
    if (
      base::nrow(data_few_sites) >= n_units_min
    ) {
      data_few_sites
    } else {
      data_unit_sites |>
        dplyr::arrange(.data[["n_sites"]], .data[["source_id"]]) |>
        dplyr::slice_head(n = n_units_min)
    }

  res <-
    dplyr::pull(data_selected, "source_id")

  return(res)
}
