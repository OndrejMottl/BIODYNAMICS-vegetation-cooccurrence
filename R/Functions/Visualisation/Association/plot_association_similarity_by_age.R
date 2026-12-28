#' @title Plot Association Similarity at a Fixed Lag Against Age
#' @description
#' Draws the similarity of slice pairs with one fixed lag against the mean
#' age of the pair, one column per continent, for one or more variants of
#' the models, with the site count of the smaller slice in a second row.
#' @param data_pairs
#' A table with one row per pair and variant and the columns
#' `continent_id`, `age_mean` (years), `model_variant`, `similarity` and
#' `n_sites_min`. The site count must not differ between variants.
#' @param vec_variant_labels
#' Named character vector of one or two variant labels, in legend order
#' (names are the values of `model_variant`). The first is drawn solid
#' with filled points, the second dotted with open points.
#' @param vec_facet_labels
#' Named character vector of continent labels, in panel order (names are
#' the values of `continent_id`).
#' @param caption
#' Character scalar or `NULL` (default). The figure caption.
#' @param base_size
#' Positive number. The base font size in points, passed to
#' [build_manuscript_theme()].
#' @return
#' A `ggplot` object (not saved). Age runs from old to young.
#' @details
#' Low similarity at a fixed lag means fast change only when it is not
#' caused by sparse data, so the site count is part of the figure.
#' @seealso [plot_association_decay()]
#' @examples
#' \dontrun{
#' plot_association_similarity_by_age(
#'   data_pairs = data_fixed_lag,
#'   vec_variant_labels = c(published = "As published"),
#'   vec_facet_labels = c(europe = "Europe")
#' )
#' }
#' @export
plot_association_similarity_by_age <- function(
  data_pairs,
  vec_variant_labels,
  vec_facet_labels,
  caption = NULL,
  base_size = 9
) {
  vec_missing_columns <-
    base::setdiff(
      base::c(
        "continent_id",
        "age_mean",
        "model_variant",
        "similarity",
        "n_sites_min"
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
    base::is.character(vec_variant_labels),
    base::length(vec_variant_labels) %in% base::c(1L, 2L),
    base::all(
      dplyr::pull(data_pairs, "model_variant") %in%
        base::names(vec_variant_labels)
    ),
    msg = stringr::str_c(
      "`vec_variant_labels` must name one or two variants and cover all ",
      "values of `model_variant`."
    )
  )

  assertthat::assert_that(
    base::is.character(vec_facet_labels),
    base::all(
      dplyr::pull(data_pairs, "continent_id") %in%
        base::names(vec_facet_labels)
    ),
    msg = "`vec_facet_labels` must cover all values of `continent_id`."
  )

  assertthat::assert_that(
    base::is.null(caption) || assertthat::is.string(caption),
    msg = "`caption` must be one string or NULL."
  )

  vec_row_labels <-
    base::c(
      similarity = "Similarity",
      n_sites_min = "Sites, smaller slice"
    )

  # The site count belongs to the pair, so it is drawn once, with the
  #   first variant.
  data_plot <-
    data_pairs |>
    dplyr::select(
      "continent_id",
      "age_mean",
      "model_variant",
      "similarity",
      "n_sites_min"
    ) |>
    tidyr::pivot_longer(
      cols = base::c("similarity", "n_sites_min"),
      names_to = "quantity",
      values_to = "value"
    ) |>
    dplyr::filter(
      .data[["quantity"]] == "similarity" |
        .data[["model_variant"]] == base::names(vec_variant_labels)[[1L]]
    ) |>
    dplyr::mutate(
      quantity = base::factor(
        .data[["quantity"]],
        levels = base::names(vec_row_labels),
        labels = base::unname(vec_row_labels)
      ),
      continent_id = base::factor(
        .data[["continent_id"]],
        levels = base::names(vec_facet_labels),
        labels = base::unname(vec_facet_labels)
      ),
      model_variant = base::factor(
        .data[["model_variant"]],
        levels = base::names(vec_variant_labels),
        labels = base::unname(vec_variant_labels)
      ),
      age_axis = .data[["age_mean"]] / 1000
    )

  vec_variant_names <-
    base::unname(vec_variant_labels)

  res <-
    data_plot |>
    ggplot2::ggplot(
      mapping = ggplot2::aes(
        x = .data[["age_axis"]],
        y = .data[["value"]],
        linetype = .data[["model_variant"]],
        shape = .data[["model_variant"]]
      )
    ) +
    ggplot2::facet_grid(
      rows = ggplot2::vars(.data[["quantity"]]),
      cols = ggplot2::vars(.data[["continent_id"]]),
      scales = "free_y"
    ) +
    ggplot2::scale_x_reverse() +
    ggplot2::scale_linetype_manual(
      values = rlang::set_names(
        base::c("solid", "dotted")[base::seq_along(vec_variant_names)],
        vec_variant_names
      ),
      name = NULL
    ) +
    ggplot2::scale_shape_manual(
      values = rlang::set_names(
        base::c(16, 1)[base::seq_along(vec_variant_names)],
        vec_variant_names
      ),
      name = NULL
    ) +
    ggplot2::labs(
      x = "Mean age of the two slices (cal ka BP)",
      y = NULL,
      caption = caption
    ) +
    build_manuscript_theme(base_size = base_size) +
    ggplot2::theme(legend.position = "top") +
    ggplot2::geom_line(colour = "grey40", linewidth = 0.5) +
    ggplot2::geom_point(colour = "black", size = 1.3)

  return(res)
}
