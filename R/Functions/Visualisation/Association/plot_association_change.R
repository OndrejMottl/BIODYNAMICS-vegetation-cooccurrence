#' @title Plot the Change of Plant Associations Through Time
#' @description
#' Draws the similarity of associations retained with increasing lag
#' (panel A) and the speed of change in one or more periods (panel B),
#' with 95 percent intervals, for each continent.
#' @param data_retained
#' A table with `continent_id`, `lag_years`, `estimate`, `lwr_95` and
#' `upr_95`.
#' @param data_change
#' A table with `continent_id`, `measure`, `estimate`, `lwr_95` and
#' `upr_95`. The measures named in `vec_measure_labels` are drawn.
#' @param vec_measure_labels
#' Named character vector: the labels of the speeds in panel B, in axis
#' order (names are values of `measure`).
#' @param vec_continent_labels
#' Named character vector: the labels of the continents, in legend order
#' (names are values of `continent_id` and of the continent palette).
#' @param lag_marked
#' Number or `NULL` (default). A lag in years marked in panel A.
#' @param caption
#' Character scalar or `NULL` (default). The figure caption.
#' @param base_size
#' Positive number. The base font size in points, passed to
#' [build_manuscript_theme()].
#' @return
#' A figure from [cowplot::plot_grid()] (not saved).
#' @details
#' Every curve starts at a lag of 0 with a similarity of 1, because the
#' values are relative to the agreement about the same slice. The line at
#' 1 (panel A) and at 0 (panel B) means no change.
#' @seealso [summarise_association_change()]
#' @examples
#' \dontrun{
#' plot_association_change(
#'   data_retained = data_retained,
#'   data_change = data_change,
#'   vec_measure_labels = c(speed = "1-11"),
#'   vec_continent_labels = c(europe = "Europe")
#' )
#' }
#' @export
plot_association_change <- function(
  data_retained,
  data_change,
  vec_measure_labels,
  vec_continent_labels,
  lag_marked = NULL,
  caption = NULL,
  base_size = 9
) {
  vec_interval_columns <-
    base::c("continent_id", "estimate", "lwr_95", "upr_95")

  assertthat::assert_that(
    base::is.data.frame(data_retained) &&
      base::all(
        base::c(vec_interval_columns, "lag_years") %in%
          base::names(data_retained)
      ),
    msg = stringr::str_c(
      "`data_retained` must hold `lag_years`, ",
      stringr::str_c(vec_interval_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::is.data.frame(data_change) &&
      base::all(
        base::c(vec_interval_columns, "measure") %in%
          base::names(data_change)
      ),
    msg = stringr::str_c(
      "`data_change` must hold `measure`, ",
      stringr::str_c(vec_interval_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::is.character(vec_measure_labels),
    base::all(
      base::names(vec_measure_labels) %in%
        dplyr::pull(data_change, "measure")
    ),
    base::length(base::names(vec_measure_labels)) > 0L,
    msg = "`vec_measure_labels` must name measures of `data_change`."
  )

  vec_colours <-
    build_manuscript_palette(domain = "continent")

  assertthat::assert_that(
    base::is.character(vec_continent_labels),
    base::length(vec_continent_labels) > 0L,
    base::all(
      base::names(vec_continent_labels) %in% base::names(vec_colours)
    ),
    base::all(
      dplyr::pull(data_retained, "continent_id") %in%
        base::names(vec_continent_labels)
    ),
    msg = stringr::str_c(
      "`vec_continent_labels` must cover all continents of ",
      "`data_retained`."
    )
  )

  assertthat::assert_that(
    base::is.null(lag_marked) || assertthat::is.number(lag_marked),
    base::is.null(caption) || assertthat::is.string(caption),
    msg = "`lag_marked` must be one number and `caption` one string."
  )

  vec_colours_used <-
    rlang::set_names(
      vec_colours[base::names(vec_continent_labels)],
      vec_continent_labels
    )

  data_retained_plot <-
    dplyr::bind_rows(
      tibble::tibble(
        continent_id = base::unique(
          dplyr::pull(data_retained, "continent_id")
        ),
        lag_years = 0,
        estimate = 1,
        lwr_95 = 1,
        upr_95 = 1
      ),
      dplyr::select(
        data_retained,
        "lag_years",
        dplyr::all_of(vec_interval_columns)
      )
    ) |>
    dplyr::mutate(
      lag_kyr = .data[["lag_years"]] / 1000,
      continent = base::factor(
        x = .data[["continent_id"]],
        levels = base::names(vec_continent_labels),
        labels = vec_continent_labels
      )
    )

  data_change_plot <-
    data_change |>
    dplyr::filter(
      .data[["measure"]] %in% base::names(vec_measure_labels),
      .data[["continent_id"]] %in% base::names(vec_continent_labels)
    ) |>
    dplyr::mutate(
      period = base::factor(
        x = .data[["measure"]],
        levels = base::names(vec_measure_labels),
        labels = vec_measure_labels
      ),
      continent = base::factor(
        x = .data[["continent_id"]],
        levels = base::names(vec_continent_labels),
        labels = vec_continent_labels
      )
    )

  list_layer_lag_marked <-
    if (
      base::is.null(lag_marked)
    ) {
      NULL
    } else {
      ggplot2::geom_vline(
        xintercept = lag_marked / 1000,
        colour = "grey40",
        linetype = "dotted",
        linewidth = 0.4
      )
    }

  plot_retained <-
    data_retained_plot |>
    ggplot2::ggplot(
      mapping = ggplot2::aes(
        x = .data[["lag_kyr"]],
        y = .data[["estimate"]],
        colour = .data[["continent"]],
        fill = .data[["continent"]],
        shape = .data[["continent"]]
      )
    ) +
    ggplot2::scale_colour_manual(
      values = vec_colours_used,
      aesthetics = base::c("colour", "fill"),
      name = NULL
    ) +
    ggplot2::scale_shape_discrete(name = NULL) +
    ggplot2::scale_x_continuous(breaks = scales::breaks_width(2)) +
    ggplot2::scale_y_continuous(
      breaks = scales::breaks_width(0.2),
      limits = base::c(
        base::min(0, dplyr::pull(data_retained_plot, "lwr_95")),
        NA
      )
    ) +
    ggplot2::labs(
      x = "Lag between time slices (kyr)",
      y = "Similarity retained"
    ) +
    build_manuscript_theme(base_size = base_size) +
    ggplot2::geom_hline(
      yintercept = 1,
      colour = "grey55",
      linewidth = 0.4
    ) +
    list_layer_lag_marked +
    ggplot2::geom_ribbon(
      mapping = ggplot2::aes(
        ymin = .data[["lwr_95"]],
        ymax = .data[["upr_95"]]
      ),
      alpha = 0.2,
      colour = NA
    ) +
    ggplot2::geom_line(linewidth = 0.6) +
    ggplot2::geom_point(size = 1.5)

  position_continent <-
    ggplot2::position_dodge(width = 0.4)

  plot_speed <-
    data_change_plot |>
    ggplot2::ggplot(
      mapping = ggplot2::aes(
        x = .data[["period"]],
        y = .data[["estimate"]],
        colour = .data[["continent"]],
        shape = .data[["continent"]]
      )
    ) +
    ggplot2::scale_colour_manual(
      values = vec_colours_used,
      name = NULL
    ) +
    ggplot2::scale_shape_discrete(name = NULL) +
    ggplot2::labs(
      x = "Period (cal ka BP)",
      y = "Speed (loss rate per kyr)"
    ) +
    build_manuscript_theme(base_size = base_size) +
    ggplot2::theme(legend.position = "none") +
    ggplot2::geom_hline(
      yintercept = 0,
      colour = "grey55",
      linewidth = 0.4
    ) +
    ggplot2::geom_errorbar(
      mapping = ggplot2::aes(
        ymin = .data[["lwr_95"]],
        ymax = .data[["upr_95"]]
      ),
      position = position_continent,
      linewidth = 0.5,
      width = 0.15
    ) +
    ggplot2::geom_point(position = position_continent, size = 1.9)

  plot_panels <-
    cowplot::plot_grid(
      plot_retained,
      plot_speed,
      labels = base::c("A", "B"),
      label_size = base_size + 2,
      nrow = 1L,
      # Panel B gets narrower with fewer periods.
      rel_widths = base::c(
        1.25,
        base::min(1, 0.4 + 0.2 * base::length(vec_measure_labels))
      ),
      align = "h",
      axis = "tb"
    )

  res <-
    if (
      base::is.null(caption)
    ) {
      plot_panels
    } else {
      cowplot::plot_grid(
        plot_panels,
        cowplot::ggdraw() +
          cowplot::draw_label(
            label = caption,
            x = 0.01,
            y = 0.95,
            hjust = 0,
            vjust = 1,
            size = base_size - 1.5,
            colour = "grey35"
          ),
        ncol = 1L,
        rel_heights = base::c(1, 0.24)
      )
    }

  return(res)
}
