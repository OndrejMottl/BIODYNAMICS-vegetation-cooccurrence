#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#       Plot paleo temporal association decay
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Draws how the similarity of residual association matrices decays with the
# lag between time slices, and how many slice pairs exceed their own
# permutation null. The two main figures use one similarity mode, for all
# fitted slices and for the slices without a covariance penalty; a
# supplementary figure compares the decay of the three modes.
# Workflow contract:
#   Run after the stage 04 association-decay component has written its
#   tables. Reads plot-ready tables only and opens no stores.
#   Writes three figures as PDF, TIFF, and PNG plus the exact CSV data of
#   each figure.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

base::source(
  here::here("R/___setup_project___.R")
)

path_output_figures <-
  here::here("Outputs/Figures/Temporal_association")
path_output_tables <-
  here::here("Outputs/Tables/Visualisation")
base::dir.create(
  path = path_output_figures,
  showWarnings = FALSE,
  recursive = TRUE
)
base::dir.create(
  path = path_output_tables,
  showWarnings = FALSE,
  recursive = TRUE
)

graphical_options <-
  load_active_config_value("graphical")
config_manuscript <-
  resolve_manuscript_graphical_options(graphical_options)
tag_date <-
  base::format(base::Sys.Date(), "%Y-%m-%d")

# The similarity mode of the main figures (the mode of the preliminary
#   analysis); the other modes appear in the supplementary comparison.
method_main <- "shared"


#----------------------------------------------------------#
# 1. Load the association-decay tables -----
#----------------------------------------------------------#

list_tables <-
  base::c(
    pairs = "paleo_temporal_association_pairs",
    decay_summary = "paleo_temporal_association_decay_summary",
    decay_curve = "paleo_temporal_association_decay_curve",
    null_by_lag = "paleo_temporal_association_null_by_lag"
  ) |>
  purrr::map(
    .f = ~ resolve_latest_dated_file_path(
      file_name_base = .x,
      path_directory = here::here("Outputs/Tables"),
      file_extension = "csv"
    ) |>
      readr::read_csv(show_col_types = FALSE)
  )

validate_manuscript_plot_data(
  data_plot = purrr::chuck(list_tables, "pairs"),
  required_columns = base::c(
    "continent_id",
    "slice_set",
    "method",
    "lag_years",
    "similarity",
    "covariance_penalty_class",
    "flag_comparable"
  )
)
validate_manuscript_plot_data(
  data_plot = purrr::chuck(list_tables, "decay_summary"),
  required_columns = base::c(
    "continent_id",
    "slice_set",
    "method",
    "min_separation"
  )
)
validate_manuscript_plot_data(
  data_plot = purrr::chuck(list_tables, "decay_curve"),
  required_columns = base::c(
    "continent_id",
    "slice_set",
    "method",
    "separation",
    "similarity_fitted",
    "lwr_95",
    "upr_95"
  )
)
validate_manuscript_plot_data(
  data_plot = purrr::chuck(list_tables, "null_by_lag"),
  required_columns = base::c(
    "continent_id",
    "slice_set",
    "method",
    "separation_lower",
    "separation_upper",
    "separation_mid",
    "n_pairs",
    "fraction_exceeding",
    "null_mean",
    "null_upr_95"
  )
)


#----------------------------------------------------------#
# 2. Prepare the plot data -----
#----------------------------------------------------------#

vec_continent_labels <-
  base::c(
    america = "North America",
    europe = "Europe",
    asia = "Northern Asia"
  )
vec_method_labels <-
  base::c(
    shared = "Shared taxa",
    union_zero = "All taxa, absent = 0",
    rarefied = "15 random shared taxa"
  )
vec_method_colours <-
  base::c(
    shared = "#0072B2",
    union_zero = "#D55E00",
    rarefied = "#009E73"
  )

# Only comparable pairs enter the figures; Northern Asia has none (see the
#   comparability table of stage 04).
data_pairs_plot <-
  purrr::chuck(list_tables, "pairs") |>
  dplyr::filter(.data[["flag_comparable"]]) |>
  dplyr::rename(separation = "lag_years")

# The decay curve is drawn only over the lags it was fitted to.
data_curve_plot <-
  purrr::chuck(list_tables, "decay_curve") |>
  dplyr::left_join(
    purrr::chuck(list_tables, "decay_summary") |>
      dplyr::select(
        "continent_id",
        "slice_set",
        "method",
        "min_separation"
      ),
    by = dplyr::join_by(continent_id, slice_set, method),
    relationship = "many-to-one"
  ) |>
  dplyr::filter(.data[["separation"]] >= .data[["min_separation"]])

data_null_plot <-
  purrr::chuck(list_tables, "null_by_lag")

vec_slice_sets <-
  base::c("all_fitted", "unpenalised")


#----------------------------------------------------------#
# 3. Build the main figures -----
#----------------------------------------------------------#

list_figures_main <-
  vec_slice_sets |>
  rlang::set_names(
    stringr::str_glue(
      "paleo_temporal_association_decay_{method_main}_{vec_slice_sets}"
    )
  ) |>
  purrr::imap(
    .f = ~ {
      figure_id <- .y
      data_pairs_figure <-
        data_pairs_plot |>
        dplyr::filter(
          .data[["method"]] == method_main,
          .data[["slice_set"]] == .x
        )
      data_curve_figure <-
        data_curve_plot |>
        dplyr::filter(
          .data[["method"]] == method_main,
          .data[["slice_set"]] == .x
        )
      data_null_figure <-
        data_null_plot |>
        dplyr::filter(
          .data[["method"]] == method_main,
          .data[["slice_set"]] == .x
        )

      base::list(
        pairs = data_pairs_figure,
        curve = data_curve_figure,
        null_by_lag = data_null_figure
      ) |>
        purrr::iwalk(
          .f = ~ readr::write_csv(
            x = .x,
            file = base::file.path(
              path_output_tables,
              stringr::str_glue("{figure_id}_{.y}_{tag_date}.csv")
            )
          )
        )

      plot_decay <-
        plot_association_decay(
          data_pairs = data_pairs_figure,
          data_curve = data_curve_figure,
          data_null_by_separation = data_null_figure,
          facet_column = "continent_id",
          vec_facet_labels = vec_continent_labels,
          separation_divisor = 1000,
          separation_label = "Lag between time slices (kyr)"
        ) +
        ggplot2::theme(text = ggplot2::element_text(size = 8))

      plot_exceedance <-
        plot_association_exceedance(
          data_null_by_separation = data_null_figure,
          facet_column = "continent_id",
          vec_facet_labels = vec_continent_labels,
          separation_divisor = 1000,
          separation_label = "Lag between time slices (kyr)"
        ) +
        ggplot2::theme(text = ggplot2::element_text(size = 8))

      cowplot::plot_grid(
        plot_decay,
        plot_exceedance,
        labels = base::c("A", "B"),
        ncol = 1L,
        rel_heights = base::c(1.3, 1),
        align = "v",
        axis = "lr"
      )
    }
  )


#----------------------------------------------------------#
# 4. Build the supplementary mode comparison -----
#----------------------------------------------------------#

# Slices without a covariance penalty only: the decay curve of each mode
#   with its bootstrap band, and the mean similarity per 1-kyr lag bin.
data_curve_modes <-
  data_curve_plot |>
  dplyr::filter(.data[["slice_set"]] == "unpenalised") |>
  dplyr::mutate(
    method = base::factor(
      .data[["method"]],
      levels = base::names(vec_method_labels)
    )
  )
data_bins_modes <-
  data_null_plot |>
  dplyr::filter(
    .data[["slice_set"]] == "unpenalised",
    .data[["continent_id"]] %in% data_curve_modes[["continent_id"]]
  ) |>
  dplyr::mutate(
    method = base::factor(
      .data[["method"]],
      levels = base::names(vec_method_labels)
    )
  )

figure_id_modes <-
  "paleo_temporal_association_decay_mode_comparison_unpenalised"

base::list(
  curve = data_curve_modes,
  lag_bins = data_bins_modes
) |>
  purrr::iwalk(
    .f = ~ readr::write_csv(
      x = .x,
      file = base::file.path(
        path_output_tables,
        stringr::str_glue("{figure_id_modes}_{.y}_{tag_date}.csv")
      )
    )
  )

plot_modes <-
  data_curve_modes |>
  ggplot2::ggplot(
    mapping = ggplot2::aes(
      x = .data[["separation"]] / 1000,
      colour = .data[["method"]],
      fill = .data[["method"]]
    )
  ) +
  ggplot2::facet_wrap(
    ggplot2::vars(.data[["continent_id"]]),
    nrow = 1L,
    labeller = ggplot2::as_labeller(vec_continent_labels)
  ) +
  ggplot2::scale_colour_manual(
    values = vec_method_colours,
    labels = vec_method_labels,
    name = "Similarity mode"
  ) +
  ggplot2::scale_fill_manual(
    values = vec_method_colours,
    labels = vec_method_labels,
    name = "Similarity mode"
  ) +
  ggplot2::guides(
    colour = ggplot2::guide_legend(nrow = 1L),
    fill = ggplot2::guide_legend(nrow = 1L)
  ) +
  ggplot2::labs(
    x = "Lag between time slices (kyr)",
    y = "Similarity of residual associations",
    caption = stringr::str_c(
      "Slices without a covariance penalty. Points: mean similarity per ",
      "1-kyr lag bin; lines and bands: decay fit (lags of 2 kyr or more) ",
      "with its 95% bootstrap interval."
    )
  ) +
  ggplot2::theme_classic() +
  ggplot2::theme(
    text = ggplot2::element_text(size = 8),
    legend.position = "top"
  ) +
  ggplot2::geom_ribbon(
    mapping = ggplot2::aes(
      ymin = .data[["lwr_95"]],
      ymax = .data[["upr_95"]]
    ),
    colour = NA,
    alpha = 0.2
  ) +
  ggplot2::geom_line(
    mapping = ggplot2::aes(y = .data[["similarity_fitted"]]),
    linewidth = 0.6
  ) +
  ggplot2::geom_point(
    data = data_bins_modes,
    mapping = ggplot2::aes(
      x = .data[["separation_mid"]] / 1000,
      y = .data[["similarity_mean"]]
    ),
    position = ggplot2::position_dodge(width = 0.4),
    size = 1.1,
    show.legend = FALSE
  )


#----------------------------------------------------------#
# 5. Save the figures -----
#----------------------------------------------------------#

list_figures <-
  base::c(
    list_figures_main,
    rlang::list2(!!figure_id_modes := plot_modes)
  )

vec_figure_files <-
  list_figures |>
  purrr::imap(
    .f = ~ save_manuscript_figure(
      plot = .x +
        ggview::canvas(
          width = config_manuscript[["width"]],
          height = config_manuscript[["height"]],
          units = config_manuscript[["units"]],
          dpi = config_manuscript[["review_dpi"]],
          bg = graphical_options[["bg"]]
        ),
      file_base = base::file.path(
        path_output_figures,
        stringr::str_glue("{.y}_{tag_date}")
      ),
      graphical_options = graphical_options
    )
  ) |>
  purrr::list_c()

base::message(
  "Saved paleo temporal association-decay figures: ",
  stringr::str_c(vec_figure_files, collapse = ", ")
)
