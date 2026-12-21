#' @title Plot Uncorrected and Ceiling-Corrected Association Decay
#' @description
#' Draws, per continent, the similarity of time-slice pairs against their
#' separation on both scales (uncorrected and divided by the
#' reproducibility ceiling), told apart by colour and shape, with the
#' decay curve fitted to the corrected similarity and its 95 % band.
#' @param data_pairs
#' A table with one row per pair and scale and the columns
#' `continent_id`, `separation`, `similarity_scale` (`"uncorrected"` or
#' `"ceiling_corrected"`) and `similarity`.
#' @param data_decay_curve
#' A table with the columns `continent_id`, `separation`,
#' `similarity_fitted`, `lwr_95` and `upr_95`.
#' @param vec_facet_labels
#' Named character vector of facet labels (names are the values of
#' `continent_id`), or `NULL` to use the values.
#' @param separation_divisor
#' Positive number. Separations are divided by it on the axis.
#' @param separation_label
#' Character scalar. The axis title for the separation.
#' @param similarity_label
#' Character scalar. The axis title for the similarity.
#' @param caption
#' Character scalar or `NULL` (default). The figure caption, for example
#' naming the continents whose decay is not identifiable.
#' @param base_size
#' Positive number. The base font size in points, passed to
#' [build_manuscript_theme()].
#' @return
#' A `ggplot` object (not saved), with one facet per continent, in the
#' shared manuscript theme.
#' @seealso [plot_association_ceiling_replicates()],
#'   [plot_association_decay()]
#' @examples
#' \dontrun{
#' plot_association_ceiling_corrected_decay(
#'   data_pairs = data_pairs,
#'   data_decay_curve = data_decay_curve,
#'   vec_facet_labels = c(europe = "Europe"),
#'   separation_divisor = 1000,
#'   separation_label = "Lag between time slices (kyr)",
#'   similarity_label = "Similarity, all taxa, absent = 0"
#' )
#' }
#' @export
plot_association_ceiling_corrected_decay <- function(
  data_pairs,
  data_decay_curve,
  vec_facet_labels = NULL,
  separation_divisor = 1,
  separation_label = "Separation",
  similarity_label = "Similarity",
  caption = NULL,
  base_size = 9
) {
  vec_missing_columns <-
    base::c(
      base::setdiff(
        base::c(
          "continent_id",
          "separation",
          "similarity_scale",
          "similarity"
        ),
        base::colnames(data_pairs)
      ),
      base::setdiff(
        base::c(
          "continent_id",
          "separation",
          "similarity_fitted",
          "lwr_95",
          "upr_95"
        ),
        base::colnames(data_decay_curve)
      )
    ) |>
    base::unique()

  assertthat::assert_that(
    base::length(vec_missing_columns) == 0L,
    msg = stringr::str_glue(
      "`data_pairs` or `data_decay_curve` lacks the columns: ",
      "{stringr::str_c(vec_missing_columns, collapse = ', ')}."
    )
  )

  assertthat::assert_that(
    base::all(
      data_pairs[["similarity_scale"]] %in%
        base::c("uncorrected", "ceiling_corrected")
    ),
    msg = stringr::str_glue(
      "`similarity_scale` must be \"uncorrected\" or ",
      "\"ceiling_corrected\"."
    )
  )

  assertthat::assert_that(
    base::is.null(caption) || assertthat::is.string(caption),
    msg = "`caption` must be one string or NULL."
  )

  assertthat::assert_that(
    base::is.numeric(separation_divisor) &&
      base::length(separation_divisor) == 1L &&
      separation_divisor > 0,
    msg = "`separation_divisor` must be one positive number."
  )

  function_labeller <-
    if (
      base::is.null(vec_facet_labels)
    ) {
      ggplot2::label_value
    } else {
      ggplot2::as_labeller(vec_facet_labels)
    }

  data_points <-
    data_pairs |>
    dplyr::mutate(
      separation_axis = .data[["separation"]] / separation_divisor
    )

  data_curve <-
    data_decay_curve |>
    dplyr::mutate(
      separation_axis = .data[["separation"]] / separation_divisor
    )

  vec_scale_labels <-
    base::c(
      uncorrected = "Uncorrected",
      ceiling_corrected = "Ceiling-corrected"
    )

  res <-
    ggplot2::ggplot() +
    ggplot2::facet_wrap(
      ggplot2::vars(.data[["continent_id"]]),
      nrow = 1L,
      labeller = function_labeller
    ) +
    ggplot2::scale_colour_manual(
      values = base::c(uncorrected = "grey60", ceiling_corrected = "black"),
      breaks = base::names(vec_scale_labels),
      labels = vec_scale_labels,
      name = NULL
    ) +
    ggplot2::scale_shape_manual(
      values = base::c(uncorrected = 1, ceiling_corrected = 16),
      breaks = base::names(vec_scale_labels),
      labels = vec_scale_labels,
      name = NULL
    ) +
    ggplot2::labs(
      x = separation_label,
      y = similarity_label,
      caption = caption
    ) +
    build_manuscript_theme(base_size = base_size) +
    ggplot2::geom_ribbon(
      data = data_curve,
      mapping = ggplot2::aes(
        x = .data[["separation_axis"]],
        ymin = .data[["lwr_95"]],
        ymax = .data[["upr_95"]]
      ),
      fill = "grey60",
      alpha = 0.3
    ) +
    ggplot2::geom_point(
      data = data_points,
      mapping = ggplot2::aes(
        x = .data[["separation_axis"]],
        y = .data[["similarity"]],
        colour = .data[["similarity_scale"]],
        shape = .data[["similarity_scale"]]
      ),
      size = 0.8,
      alpha = 0.6
    ) +
    ggplot2::geom_line(
      data = data_curve,
      mapping = ggplot2::aes(
        x = .data[["separation_axis"]],
        y = .data[["similarity_fitted"]]
      ),
      linewidth = 0.6
    )

  return(res)
}
