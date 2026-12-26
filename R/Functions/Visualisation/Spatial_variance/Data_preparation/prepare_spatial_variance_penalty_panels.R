#' @title Split Spatial Variance Panels By Covariance Penalty
#' @description
#' Gives every taxonomic resolution one panel per form of the covariance
#' penalty, so that spatial variance figures and their summaries never
#' pool shares of models with a different penalty form. Units that keep
#' the half-lasso fit of production are left out.
#' @param data_plot
#' Data frame returned by [prepare_spatial_variance_plot_data()] with the
#' additional column `penalty_form` (`"none"`, `"ridge"` or
#' `"production_kept"`).
#' @return
#' `data_plot` without the `"production_kept"` rows, with
#' `resolution_label` as a factor of resolution and penalty form on two
#' lines (for example "Genus" above "ridge penalty"). The levels follow
#' the order of the resolutions, `"none"` before `"ridge"`, and hold only
#' the combinations in the data.
#' @details
#' The summary and plot functions of the spatial variance figures group
#' and facet by `resolution_label`, so they work on the result without a
#' change. The size of the association share depends on the penalty form,
#' because ridge shrinks associations and no penalty does not.
#' @seealso [prepare_spatial_variance_plot_data()]
#' @examples
#' \dontrun{
#' prepare_spatial_variance_penalty_panels(data_plot = data_paleo_plot)
#' }
#' @export
prepare_spatial_variance_penalty_panels <- function(data_plot) {
  assertthat::assert_that(
    base::is.data.frame(data_plot),
    msg = "`data_plot` must be a data frame."
  )

  assertthat::assert_that(
    base::all(
      base::c("resolution_label", "penalty_form") %in%
        base::names(data_plot)
    ),
    msg = "`data_plot` must hold `resolution_label` and `penalty_form`."
  )

  assertthat::assert_that(
    base::is.factor(dplyr::pull(data_plot, "resolution_label")),
    msg = "`resolution_label` must be a factor."
  )

  vec_penalty_labels <-
    base::c(
      none = "no penalty",
      ridge = "ridge penalty"
    )

  vec_forms_unknown <-
    base::setdiff(
      dplyr::pull(data_plot, "penalty_form"),
      base::c(base::names(vec_penalty_labels), "production_kept")
    )

  if (
    base::length(vec_forms_unknown) > 0L
  ) {
    cli::cli_abort(
      c(
        "Every unit needs a known penalty form.",
        "x" = "Found: {vec_forms_unknown}"
      )
    )
  }

  data_panels <-
    tidyr::expand_grid(
      resolution = base::levels(
        dplyr::pull(data_plot, "resolution_label")
      ),
      penalty = base::unname(vec_penalty_labels)
    )

  vec_panel_levels <-
    stringr::str_c(
      dplyr::pull(data_panels, "resolution"),
      "\n",
      dplyr::pull(data_panels, "penalty")
    )

  res <-
    data_plot |>
    dplyr::filter(.data[["penalty_form"]] != "production_kept") |>
    dplyr::mutate(
      resolution_label = stringr::str_c(
        .data[["resolution_label"]],
        "\n",
        base::unname(vec_penalty_labels[.data[["penalty_form"]]])
      ) |>
        base::factor(levels = vec_panel_levels) |>
        base::droplevels()
    )

  return(res)
}
