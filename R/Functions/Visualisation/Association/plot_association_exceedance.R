#' @title Plot the Fraction of Model Pairs Exceeding Their Null
#' @description
#' Draws, per separation bin and group, the fraction of model pairs whose
#' similarity is above the 97.5th percentile of their own permutation
#' null, against the fraction expected by chance.
#' @param data_null_by_separation
#' A table from [summarise_association_null_by_separation()] with the
#' columns `separation_lower`, `separation_upper`, `separation_mid`,
#' `fraction_exceeding`, `n_pairs` and `facet_column`.
#' @param facet_column
#' Character scalar. The grouping column, one facet per value.
#' @param vec_facet_labels
#' Named character vector of facet labels (names are the values of
#' `facet_column`), or `NULL` to use the values.
#' @param separation_divisor
#' Positive number. Separations are divided by it on the axis.
#' @param separation_label
#' Character scalar. The axis title for the separation.
#' @param chance_fraction
#' Number in 0 to 1. The fraction expected to exceed by chance, drawn as
#' a dashed line (0.025 for the 97.5th percentile).
#' @param base_size
#' Positive number. The base font size in points, passed to
#' [build_manuscript_theme()].
#' @return
#' A `ggplot` object (not saved), with one bar per bin, in the shared
#' manuscript theme.
#' @seealso [plot_association_decay()]
#' @examples
#' \dontrun{
#' plot_association_exceedance(
#'   data_null_by_separation = data_null_union_zero,
#'   facet_column = "continent_id",
#'   separation_divisor = 1000,
#'   separation_label = "Lag between time slices (kyr)"
#' )
#' }
#' @export
plot_association_exceedance <- function(
  data_null_by_separation,
  facet_column,
  vec_facet_labels = NULL,
  separation_divisor = 1,
  separation_label = "Separation",
  chance_fraction = 0.025,
  base_size = 9
) {
  assertthat::assert_that(
    base::is.character(facet_column) && base::length(facet_column) == 1L,
    msg = "`facet_column` must be one column name."
  )

  vec_missing_columns <-
    base::setdiff(
      base::c(
        "separation_lower",
        "separation_upper",
        "separation_mid",
        "n_pairs",
        "fraction_exceeding",
        facet_column
      ),
      base::colnames(data_null_by_separation)
    )

  assertthat::assert_that(
    base::length(vec_missing_columns) == 0L,
    msg = stringr::str_glue(
      "`data_null_by_separation` lacks the columns: ",
      "{stringr::str_c(vec_missing_columns, collapse = ', ')}."
    )
  )

  assertthat::assert_that(
    base::is.numeric(separation_divisor) &&
      base::length(separation_divisor) == 1L &&
      separation_divisor > 0,
    msg = "`separation_divisor` must be one positive number."
  )

  assertthat::assert_that(
    base::is.numeric(chance_fraction) &&
      base::length(chance_fraction) == 1L &&
      chance_fraction >= 0 &&
      chance_fraction <= 1,
    msg = "`chance_fraction` must be one number in 0 to 1."
  )

  function_labeller <-
    if (
      base::is.null(vec_facet_labels)
    ) {
      ggplot2::label_value
    } else {
      ggplot2::as_labeller(vec_facet_labels)
    }

  data_plot <-
    data_null_by_separation |>
    dplyr::mutate(
      separation_lower_axis = .data[["separation_lower"]] /
        separation_divisor,
      separation_upper_axis = .data[["separation_upper"]] /
        separation_divisor
    )

  res <-
    data_plot |>
    ggplot2::ggplot() +
    ggplot2::facet_wrap(
      ggplot2::vars(.data[[facet_column]]),
      nrow = 1L,
      labeller = function_labeller
    ) +
    ggplot2::scale_y_continuous(
      limits = base::c(0, 1),
      labels = scales::label_percent()
    ) +
    ggplot2::labs(
      x = separation_label,
      y = "Pairs above their own null"
    ) +
    build_manuscript_theme(base_size = base_size) +
    ggplot2::geom_hline(
      yintercept = chance_fraction,
      linetype = "dashed",
      colour = "grey40"
    ) +
    ggplot2::geom_rect(
      mapping = ggplot2::aes(
        xmin = .data[["separation_lower_axis"]],
        xmax = .data[["separation_upper_axis"]],
        ymin = 0,
        ymax = .data[["fraction_exceeding"]]
      ),
      fill = "grey30",
      colour = "white",
      linewidth = 0.2
    )

  return(res)
}
