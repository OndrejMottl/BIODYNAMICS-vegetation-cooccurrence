#' @title Plot Association Similarity Against Separation
#' @description
#' Draws the similarity of every model pair against its separation, one
#' facet per group, with the binned permutation null as a light grey
#' envelope whose upper edge is dashed, and the fitted decay curve (black
#' line) with its bootstrap band (darker grey).
#' @param data_pairs
#' A pair table with the columns `separation`, `similarity`,
#' `covariance_penalty_class` and `facet_column`. Rows with a missing
#' similarity are left out.
#' @param data_curve
#' A table from [predict_association_decay()] with the columns
#' `separation`, `similarity_fitted`, `lwr_95`, `upr_95` and
#' `facet_column` (may have zero rows).
#' @param data_curve_secondary
#' `NULL` (default), or a second curve with the columns `separation`,
#' `similarity_fitted` and `facet_column`, drawn as a dotted black line
#' without a band (for example the decay before a correction).
#' @param data_null_by_separation
#' A table from [summarise_association_null_by_separation()] with the
#' columns `separation_mid`, `null_mean`, `null_upr_95` and
#' `facet_column`.
#' @param facet_column
#' Character scalar. The grouping column, one facet per value.
#' @param vec_facet_labels
#' Named character vector of facet labels (names are the values of
#' `facet_column`), or `NULL` to use the values.
#' @param separation_divisor
#' Positive number. Separations are divided by it on the axis (for example
#' 1000 to show years as kyr).
#' @param separation_label
#' Character scalar. The axis title for the separation.
#' @param base_size
#' Positive number. The base font size in points, passed to
#' [build_manuscript_theme()].
#' @return
#' A `ggplot` object (not saved). Points are coloured and shaped by
#' covariance penalty class, with the colours of
#' `build_manuscript_palette(domain = "covariance_penalty")`, and the
#' shared manuscript theme.
#' @details
#' The legend names the penalised models "ridge", because in the
#' association records every model with a covariance penalty that enters a
#' comparison is a ridge refit.
#' @seealso [plot_association_exceedance()]
#' @examples
#' \dontrun{
#' plot_association_decay(
#'   data_pairs = data_pairs_union_zero,
#'   data_curve = data_curve_union_zero,
#'   data_null_by_separation = data_null_union_zero,
#'   facet_column = "continent_id",
#'   separation_divisor = 1000,
#'   separation_label = "Lag between time slices (kyr)"
#' )
#' }
#' @export
plot_association_decay <- function(
  data_pairs,
  data_curve,
  data_null_by_separation,
  facet_column,
  vec_facet_labels = NULL,
  separation_divisor = 1,
  separation_label = "Separation",
  base_size = 9,
  data_curve_secondary = NULL
) {
  assertthat::assert_that(
    base::is.character(facet_column) && base::length(facet_column) == 1L,
    msg = "`facet_column` must be one column name."
  )

  vec_missing_pairs <-
    base::setdiff(
      base::c(
        "separation",
        "similarity",
        "covariance_penalty_class",
        facet_column
      ),
      base::colnames(data_pairs)
    )

  vec_missing_curve <-
    base::setdiff(
      base::c(
        "separation",
        "similarity_fitted",
        "lwr_95",
        "upr_95",
        facet_column
      ),
      base::colnames(data_curve)
    )

  vec_missing_null <-
    base::setdiff(
      base::c("separation_mid", "null_mean", "null_upr_95", facet_column),
      base::colnames(data_null_by_separation)
    )

  assertthat::assert_that(
    base::length(vec_missing_pairs) == 0L,
    msg = stringr::str_glue(
      "`data_pairs` lacks the columns: ",
      "{stringr::str_c(vec_missing_pairs, collapse = ', ')}."
    )
  )

  assertthat::assert_that(
    base::length(vec_missing_curve) == 0L,
    msg = stringr::str_glue(
      "`data_curve` lacks the columns: ",
      "{stringr::str_c(vec_missing_curve, collapse = ', ')}."
    )
  )

  assertthat::assert_that(
    base::length(vec_missing_null) == 0L,
    msg = stringr::str_glue(
      "`data_null_by_separation` lacks the columns: ",
      "{stringr::str_c(vec_missing_null, collapse = ', ')}."
    )
  )

  assertthat::assert_that(
    base::is.numeric(separation_divisor) &&
      base::length(separation_divisor) == 1L &&
      separation_divisor > 0,
    msg = "`separation_divisor` must be one positive number."
  )

  assertthat::assert_that(
    base::is.null(data_curve_secondary) ||
      base::all(
        base::c("separation", "similarity_fitted", facet_column) %in%
          base::colnames(data_curve_secondary)
      ),
    msg = stringr::str_c(
      "`data_curve_secondary` must be NULL or hold `separation`, ",
      "`similarity_fitted` and the facet column."
    )
  )

  vec_penalty_colours <-
    build_manuscript_palette(domain = "covariance_penalty")

  vec_penalty_labels <-
    base::c(
      both_unpenalised = "Neither model ridge",
      mixed = "One model ridge",
      both_penalised = "Both models ridge"
    )

  vec_penalty_shapes <-
    base::c(
      both_unpenalised = 16,
      mixed = 17,
      both_penalised = 15
    )

  function_labeller <-
    if (
      base::is.null(vec_facet_labels)
    ) {
      ggplot2::label_value
    } else {
      ggplot2::as_labeller(vec_facet_labels)
    }

  data_pairs_plot <-
    data_pairs |>
    dplyr::filter(!base::is.na(.data[["similarity"]])) |>
    dplyr::mutate(
      separation_axis = .data[["separation"]] / separation_divisor,
      covariance_penalty_class = base::factor(
        .data[["covariance_penalty_class"]],
        levels = base::names(vec_penalty_colours)
      )
    )

  data_curve_plot <-
    data_curve |>
    dplyr::mutate(
      separation_axis = .data[["separation"]] / separation_divisor
    )

  data_null_plot <-
    data_null_by_separation |>
    dplyr::mutate(
      separation_axis = .data[["separation_mid"]] / separation_divisor
    )

  res <-
    data_pairs_plot |>
    ggplot2::ggplot(
      mapping = ggplot2::aes(
        x = .data[["separation_axis"]],
        y = .data[["similarity"]]
      )
    ) +
    ggplot2::facet_wrap(
      ggplot2::vars(.data[[facet_column]]),
      nrow = 1L,
      labeller = function_labeller
    ) +
    ggplot2::scale_colour_manual(
      values = vec_penalty_colours,
      labels = vec_penalty_labels,
      name = "Covariance penalty",
      drop = FALSE
    ) +
    ggplot2::scale_shape_manual(
      values = vec_penalty_shapes,
      labels = vec_penalty_labels,
      name = "Covariance penalty",
      drop = FALSE
    ) +
    ggplot2::labs(
      x = separation_label,
      y = "Similarity of residual associations"
    ) +
    build_manuscript_theme(base_size = base_size) +
    ggplot2::geom_ribbon(
      data = data_null_plot,
      mapping = ggplot2::aes(
        x = .data[["separation_axis"]],
        ymin = .data[["null_mean"]],
        ymax = .data[["null_upr_95"]]
      ),
      inherit.aes = FALSE,
      fill = "grey88",
      na.rm = TRUE
    ) +
    ggplot2::geom_ribbon(
      data = data_curve_plot,
      mapping = ggplot2::aes(
        x = .data[["separation_axis"]],
        ymin = .data[["lwr_95"]],
        ymax = .data[["upr_95"]]
      ),
      inherit.aes = FALSE,
      fill = "grey40",
      alpha = 0.35,
      na.rm = TRUE
    ) +
    ggplot2::geom_line(
      data = data_curve_plot,
      mapping = ggplot2::aes(
        x = .data[["separation_axis"]],
        y = .data[["similarity_fitted"]]
      ),
      inherit.aes = FALSE,
      colour = "black",
      linewidth = 0.6,
      na.rm = TRUE
    ) +
    ggplot2::geom_line(
      data = data_null_plot,
      mapping = ggplot2::aes(
        x = .data[["separation_axis"]],
        y = .data[["null_upr_95"]]
      ),
      inherit.aes = FALSE,
      colour = "grey45",
      linetype = "dashed",
      linewidth = 0.4,
      na.rm = TRUE
    ) +
    ggplot2::geom_point(
      mapping = ggplot2::aes(
        colour = .data[["covariance_penalty_class"]],
        shape = .data[["covariance_penalty_class"]]
      ),
      size = 0.9,
      alpha = 0.7
    )

  if (
    !base::is.null(data_curve_secondary)
  ) {
    res <-
      res +
      ggplot2::geom_line(
        data = dplyr::mutate(
          data_curve_secondary,
          separation_axis = .data[["separation"]] / separation_divisor
        ),
        mapping = ggplot2::aes(
          x = .data[["separation_axis"]],
          y = .data[["similarity_fitted"]]
        ),
        inherit.aes = FALSE,
        colour = "black",
        linetype = "dotted",
        linewidth = 0.6,
        na.rm = TRUE
      )
  }

  return(res)
}
