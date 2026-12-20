#' @title Plot the Reproducibility Ceiling of Association Matrices
#' @description
#' Draws, per model and similarity method, the similarity of every two
#' converged seed replicates (points, coloured by covariance penalty),
#' their median (bar), the refit with the production seed against the
#' production fit (cross), and the band thresholds of the decision rule
#' (dashed lines).
#' @param data_replicate_pairs
#' A table with one row per pair and the columns `model_label` (character
#' or factor; the factor order sets the order of the models), `method`,
#' `pair_type` (`"seed_pair"` or `"production_check"`), `similarity` and
#' `covariance_penalty`.
#' @param vec_band_thresholds
#' Numeric vector. The band thresholds, drawn as dashed lines.
#' @param vec_penalty_colours
#' Named character vector of colours, with one name per value of
#' `covariance_penalty` in the data.
#' @param vec_method_labels
#' Named character vector of facet labels (names are the values of
#' `method`), or `NULL` to use the values.
#' @param jitter_seed
#' Integer scalar. The seed of the vertical jitter of the seed-pair points,
#' so that the figure is reproducible.
#' @param base_size
#' Positive number. The base font size in points, passed to
#' [build_manuscript_theme()].
#' @return
#' A `ggplot` object (not saved), with one facet per method, in the shared
#' manuscript theme.
#' @seealso [plot_association_ceiling_corrected_decay()]
#' @examples
#' \dontrun{
#' plot_association_ceiling_replicates(
#'   data_replicate_pairs = data_replicate_pairs,
#'   vec_band_thresholds = c(0.65, 0.85),
#'   vec_penalty_colours = c(unpenalised = "#332288", penalised = "#DDCC77"),
#'   vec_method_labels = c(union_zero = "All taxa, absent = 0"),
#'   jitter_seed = 900723L
#' )
#' }
#' @export
plot_association_ceiling_replicates <- function(
  data_replicate_pairs,
  vec_band_thresholds,
  vec_penalty_colours,
  vec_method_labels = NULL,
  jitter_seed,
  base_size = 9
) {
  vec_missing_columns <-
    base::setdiff(
      base::c(
        "model_label",
        "method",
        "pair_type",
        "similarity",
        "covariance_penalty"
      ),
      base::colnames(data_replicate_pairs)
    )

  assertthat::assert_that(
    base::length(vec_missing_columns) == 0L,
    msg = stringr::str_glue(
      "`data_replicate_pairs` lacks the columns: ",
      "{stringr::str_c(vec_missing_columns, collapse = ', ')}."
    )
  )

  assertthat::assert_that(
    base::all(
      data_replicate_pairs[["pair_type"]] %in%
        base::c("seed_pair", "production_check")
    ),
    msg = stringr::str_glue(
      "`pair_type` must be \"seed_pair\" or \"production_check\"."
    )
  )

  assertthat::assert_that(
    base::is.numeric(vec_band_thresholds) &&
      base::length(vec_band_thresholds) >= 1L,
    msg = "`vec_band_thresholds` must be a numeric vector."
  )

  assertthat::assert_that(
    base::is.character(vec_penalty_colours) &&
      base::all(
        base::unique(data_replicate_pairs[["covariance_penalty"]]) %in%
          base::names(vec_penalty_colours)
      ),
    msg = stringr::str_glue(
      "`vec_penalty_colours` must name a colour for every value of ",
      "`covariance_penalty`."
    )
  )

  assertthat::assert_that(
    base::is.numeric(jitter_seed) && base::length(jitter_seed) == 1L,
    msg = "`jitter_seed` must be one number."
  )

  function_labeller <-
    if (
      base::is.null(vec_method_labels)
    ) {
      ggplot2::label_value
    } else {
      ggplot2::as_labeller(vec_method_labels)
    }

  data_seed_pairs <-
    data_replicate_pairs |>
    dplyr::filter(.data[["pair_type"]] == "seed_pair")

  # The median of the seed pairs of each model, and the production check,
  #   share one layer so that one shape legend explains both markers.
  data_markers <-
    dplyr::bind_rows(
      data_seed_pairs |>
        dplyr::summarise(
          similarity = stats::median(.data[["similarity"]]),
          .by = dplyr::all_of(base::c("model_label", "method"))
        ) |>
        dplyr::mutate(marker_type = "median"),
      data_replicate_pairs |>
        dplyr::filter(.data[["pair_type"]] == "production_check") |>
        dplyr::select("model_label", "method", "similarity") |>
        dplyr::mutate(marker_type = "production_check")
    )

  res <-
    ggplot2::ggplot() +
    ggplot2::facet_wrap(
      ggplot2::vars(.data[["method"]]),
      ncol = 1L,
      labeller = function_labeller
    ) +
    ggplot2::scale_colour_manual(
      values = vec_penalty_colours,
      labels = stringr::str_to_sentence,
      name = "Covariance penalty"
    ) +
    ggplot2::scale_shape_manual(
      values = base::c(median = 124, production_check = 4),
      breaks = base::c("median", "production_check"),
      labels = base::c(
        median = "Median of the seed pairs",
        production_check = "Production seed against production fit"
      ),
      name = NULL
    ) +
    ggplot2::labs(
      x = "Similarity of residual association matrices",
      y = NULL
    ) +
    build_manuscript_theme(base_size = base_size) +
    ggplot2::theme(legend.box = "vertical") +
    ggplot2::geom_vline(
      xintercept = vec_band_thresholds,
      linetype = "dashed",
      colour = "grey50",
      linewidth = 0.4
    ) +
    ggplot2::geom_point(
      data = data_seed_pairs,
      mapping = ggplot2::aes(
        x = .data[["similarity"]],
        y = .data[["model_label"]],
        colour = .data[["covariance_penalty"]]
      ),
      position = ggplot2::position_jitter(
        width = 0,
        height = 0.15,
        seed = jitter_seed
      ),
      size = 0.8,
      alpha = 0.6
    ) +
    ggplot2::geom_point(
      data = data_markers,
      mapping = ggplot2::aes(
        x = .data[["similarity"]],
        y = .data[["model_label"]],
        shape = .data[["marker_type"]]
      ),
      size = 3,
      colour = "black"
    )

  return(res)
}
