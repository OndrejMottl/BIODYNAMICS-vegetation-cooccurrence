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
  load_active_config_value(value = "graphical")
config_manuscript <-
  resolve_manuscript_graphical_options(graphical_options = graphical_options)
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
    "min_separation",
    "n_rarefied_taxa",
    "min_share_bootstrap_converged",
    "min_half_lives_spanned",
    "n_bootstrap",
    "n_bootstrap_converged",
    "n_half_lives_spanned",
    "flag_identifiable"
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

data_decay_summary <-
  purrr::chuck(list_tables, "decay_summary")

# Settings of the analysis, read from the tables they were used in.
value_min_separation_kyr <-
  base::unique(dplyr::pull(data_decay_summary, "min_separation")) / 1000
value_n_rarefied_taxa <-
  base::unique(dplyr::pull(data_decay_summary, "n_rarefied_taxa"))
value_min_share_converged <-
  base::unique(
    dplyr::pull(data_decay_summary, "min_share_bootstrap_converged")
  )
value_min_half_lives <-
  base::unique(dplyr::pull(data_decay_summary, "min_half_lives_spanned"))
value_lag_bin_kyr <-
  purrr::chuck(list_tables, "null_by_lag") |>
  dplyr::mutate(
    bin_width = .data[["separation_upper"]] - .data[["separation_lower"]]
  ) |>
  dplyr::pull("bin_width") |>
  base::unique() / 1000

assertthat::assert_that(
  base::length(value_min_separation_kyr) == 1L,
  base::length(value_n_rarefied_taxa) == 1L,
  base::length(value_lag_bin_kyr) == 1L,
  base::length(value_min_share_converged) == 1L,
  base::length(value_min_half_lives) == 1L,
  msg = stringr::str_c(
    "The association-decay tables must share one minimum lag, one ",
    "rarefied subset size, one lag-bin width and one identifiability rule."
  )
)

text_identifiability_rule <-
  stringr::str_c(
    "A decay counts as identifiable when at least ",
    base::round(100 * value_min_share_converged),
    "% of its bootstrap fits converge and its fitted lags span at least ",
    value_min_half_lives,
    " half-lives."
  )

vec_method_labels <-
  base::c(
    shared = "Shared taxa",
    union_zero = "All taxa, absent = 0",
    rarefied = stringr::str_c(value_n_rarefied_taxa, " random shared taxa")
  )
vec_method_colours <-
  build_manuscript_palette(domain = "similarity_mode")
vec_method_linetypes <-
  base::c(
    shared = "solid",
    union_zero = "dashed",
    rarefied = "dotted"
  )
vec_method_shapes <-
  base::c(
    shared = 16,
    union_zero = 17,
    rarefied = 15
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
    data_decay_summary |>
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

# Fits whose decay cannot be identified (too few converged bootstrap fits,
#   or lags spanning too few half-lives; see the stage 04 decay summary),
#   named in the figure captions.
data_decay_unidentifiable <-
  data_decay_summary |>
  dplyr::filter(!.data[["flag_identifiable"]]) |>
  dplyr::mutate(
    continent_label = base::unname(
      vec_continent_labels[.data[["continent_id"]]]
    ),
    method_label = stringr::str_to_lower(
      base::unname(vec_method_labels[.data[["method"]]])
    ),
    text_fit_status = stringr::str_c(
      "(",
      .data[["n_bootstrap_converged"]],
      " of ",
      .data[["n_bootstrap"]],
      " fits converged; fitted lags span ",
      base::format(
        base::round(.data[["n_half_lives_spanned"]], digits = 1),
        nsmall = 1
      ),
      " half-lives)"
    )
  )

#----------------------------------------------------------#
# 3. Build the main figures -----
#----------------------------------------------------------#

text_caption_main <-
  stringr::str_c(
    "A: points, slice pairs; light grey band, mean to 97.5th percentile of ",
    "the permutation null per ",
    value_lag_bin_kyr,
    "-kyr lag bin (dashed: its upper edge); black line and dark grey band, ",
    "decay fitted on lags of ",
    value_min_separation_kyr,
    " kyr or more, with its 95% bootstrap interval. B: share of pairs ",
    "above the 97.5th percentile of their own null; dashed line, the 2.5% ",
    "expected by chance. ",
    text_identifiability_rule
  )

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
      data_unidentifiable_figure <-
        data_decay_unidentifiable |>
        dplyr::filter(
          .data[["method"]] == method_main,
          .data[["slice_set"]] == .x
        )

      text_unidentifiable <-
        if (
          base::nrow(data_unidentifiable_figure) > 0L
        ) {
          stringr::str_c(
            " Not identifiable: ",
            stringr::str_c(
              dplyr::pull(data_unidentifiable_figure, "continent_label"),
              " ",
              dplyr::pull(data_unidentifiable_figure, "text_fit_status"),
              collapse = "; "
            ),
            "."
          )
        } else {
          ""
        }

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
          separation_label = "Lag between time slices (kyr)",
          base_size = 8
        )

      plot_exceedance <-
        plot_association_exceedance(
          data_null_by_separation = data_null_figure,
          facet_column = "continent_id",
          vec_facet_labels = vec_continent_labels,
          separation_divisor = 1000,
          separation_label = "Lag between time slices (kyr)",
          base_size = 8
        ) +
        ggplot2::labs(
          caption = stringr::str_wrap(
            string = stringr::str_c(text_caption_main, text_unidentifiable),
            width = 150
          )
        )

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
#   with its bootstrap band, and the mean similarity per lag bin.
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
    .data[["continent_id"]] %in% dplyr::pull(data_curve_modes, "continent_id")
  ) |>
  dplyr::mutate(
    method = base::factor(
      .data[["method"]],
      levels = base::names(vec_method_labels)
    )
  )
data_unidentifiable_modes <-
  data_decay_unidentifiable |>
  dplyr::filter(.data[["slice_set"]] == "unpenalised")

text_unidentifiable_modes <-
  if (
    base::nrow(data_unidentifiable_modes) > 0L
  ) {
    stringr::str_c(
      " Not identifiable: ",
      stringr::str_c(
        dplyr::pull(data_unidentifiable_modes, "continent_label"),
        ", ",
        dplyr::pull(data_unidentifiable_modes, "method_label"),
        " ",
        dplyr::pull(data_unidentifiable_modes, "text_fit_status"),
        collapse = "; "
      ),
      "."
    )
  } else {
    ""
  }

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
      fill = .data[["method"]],
      linetype = .data[["method"]],
      shape = .data[["method"]]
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
  ggplot2::scale_linetype_manual(
    values = vec_method_linetypes,
    labels = vec_method_labels,
    name = "Similarity mode"
  ) +
  ggplot2::scale_shape_manual(
    values = vec_method_shapes,
    labels = vec_method_labels,
    name = "Similarity mode"
  ) +
  ggplot2::guides(
    colour = ggplot2::guide_legend(nrow = 1L),
    fill = ggplot2::guide_legend(nrow = 1L),
    linetype = ggplot2::guide_legend(nrow = 1L),
    shape = ggplot2::guide_legend(nrow = 1L)
  ) +
  ggplot2::labs(
    x = "Lag between time slices (kyr)",
    y = "Similarity of residual associations",
    caption = stringr::str_wrap(
      string = stringr::str_c(
        "Slices without a covariance penalty. Points: mean similarity per ",
        value_lag_bin_kyr,
        "-kyr lag bin; lines and bands: decay fitted on lags of ",
        value_min_separation_kyr,
        " kyr or more, with its 95% bootstrap interval. ",
        text_identifiability_rule,
        text_unidentifiable_modes
      ),
      width = 150
    )
  ) +
  build_manuscript_theme(base_size = 8) +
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
    size = 1.1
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
