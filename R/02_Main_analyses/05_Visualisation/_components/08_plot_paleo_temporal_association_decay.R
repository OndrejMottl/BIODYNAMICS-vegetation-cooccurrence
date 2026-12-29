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
# permutation null. All figures are supplementary: the slices share most of
# their sites, which makes slices close in time look alike, and the decay
# is not corrected for that (the main result is drawn by component 09). The
# first figure uses one similarity mode and all fitted slices: those
# without a covariance penalty, and those refitted with a ridge penalty.
# The others show the slices without a covariance penalty, and the three
# modes on them.
# In the first two figures the main curve is the decay of the
# ceiling-corrected similarity; the points, the null and the dotted curve
# are uncorrected.
# Workflow contract:
#   Run after the stage 04 association-decay component and then
#   R/03_Supplementary_analyses/Sensitivity/Modelling/Association_ceiling/
#   analyse_association_ceiling.R have written their tables. Reads
#   plot-ready tables only and opens no stores.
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

# The similarity mode of the first two figures (that of the preliminary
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
    null_by_lag = "paleo_temporal_association_null_by_lag",
    corrected_summary = "paleo_association_ceiling_corrected_decay_summary",
    corrected_curve = "paleo_association_ceiling_corrected_decay_curve",
    corrected_loss = "paleo_association_ceiling_corrected_decay_loss"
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
validate_manuscript_plot_data(
  data_plot = purrr::chuck(list_tables, "corrected_summary"),
  required_columns = base::c(
    "continent_id",
    "slice_set",
    "method",
    "similarity_scale",
    "half_life",
    "n_bootstrap",
    "n_bootstrap_converged",
    "n_half_lives_spanned",
    "flag_identifiable"
  )
)
validate_manuscript_plot_data(
  data_plot = purrr::chuck(list_tables, "corrected_curve"),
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
  data_plot = purrr::chuck(list_tables, "corrected_loss"),
  required_columns = base::c(
    "continent_id",
    "slice_set",
    "method",
    "separation_start",
    "separation_end",
    "loss_per_unit",
    "loss_per_unit_lwr_95",
    "loss_per_unit_upr_95",
    "flag_window_in_fit"
  )
)

# The ceiling analysis repeats the uncorrected decay it started from. If
#   that differs from the latest decay summary, it was run on older tables.
data_check_uncorrected <-
  purrr::chuck(list_tables, "corrected_summary") |>
  dplyr::filter(.data[["similarity_scale"]] == "uncorrected") |>
  dplyr::select(
    "continent_id",
    "slice_set",
    "method",
    half_life_ceiling_run = "half_life"
  ) |>
  dplyr::left_join(
    dplyr::select(
      purrr::chuck(list_tables, "decay_summary"),
      "continent_id",
      "slice_set",
      "method",
      "half_life"
    ),
    by = dplyr::join_by(continent_id, slice_set, method),
    relationship = "one-to-one"
  )

if (
  !base::isTRUE(
    base::all.equal(
      dplyr::pull(data_check_uncorrected, "half_life_ceiling_run"),
      dplyr::pull(data_check_uncorrected, "half_life")
    )
  )
) {
  cli::cli_abort(
    c(
      "The ceiling-corrected decay does not belong to the latest decay
      tables.",
      "i" = "Rerun {.file analyse_association_ceiling.R} first."
    )
  )
}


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

data_curve_corrected_plot <-
  purrr::chuck(list_tables, "corrected_curve") |>
  dplyr::filter(
    .data[["separation"]] >= 1000 * value_min_separation_kyr
  )

# Written into the panels: the loss of similarity per kyr over a fixed
#   window of lags.
data_loss_plot <-
  purrr::chuck(list_tables, "corrected_loss") |>
  dplyr::filter(.data[["flag_window_in_fit"]]) |>
  dplyr::mutate(
    dplyr::across(
      .cols = dplyr::starts_with("loss_per_unit"),
      .fns = ~ scales::number(x = .x, accuracy = 0.001)
    ),
    label = stringr::str_c(
      "Loss of similarity per kyr:\n",
      .data[["loss_per_unit"]],
      " (",
      .data[["loss_per_unit_lwr_95"]],
      " to ",
      .data[["loss_per_unit_upr_95"]],
      ")"
    )
  )

data_null_plot <-
  purrr::chuck(list_tables, "null_by_lag")

vec_slice_sets <-
  base::c("all_fitted", "unpenalised")

# Fits whose decay cannot be identified (too few converged bootstrap fits,
#   or lags spanning too few half-lives; see the stage 04 decay summary),
#   named in the figure captions. The corrected fits are the main curves.
data_decay_unidentifiable <-
  dplyr::bind_rows(
    dplyr::mutate(data_decay_summary, similarity_scale = "uncorrected"),
    purrr::chuck(list_tables, "corrected_summary") |>
      dplyr::filter(.data[["similarity_scale"]] == "ceiling_corrected")
  ) |>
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
# 3. Build the decay figures -----
#----------------------------------------------------------#

text_loss_window <-
  data_loss_plot |>
  dplyr::distinct(.data[["separation_start"]], .data[["separation_end"]]) |>
  dplyr::mutate(
    window = stringr::str_c(
      .data[["separation_start"]] / 1000,
      " to ",
      .data[["separation_end"]] / 1000
    )
  ) |>
  dplyr::pull("window")

assertthat::assert_that(
  base::length(text_loss_window) == 1L,
  msg = "The loss per kyr must be given for one window of lags."
)

# Belongs to every figure of this script.
text_shared_sites <-
  stringr::str_c(
    "Not corrected for shared sites: slices share most of their sites, ",
    "which makes slices close in time look alike. "
  )

text_caption_main <-
  stringr::str_c(
    "A: light grey band, mean to 97.5th percentile of the permutation null ",
    "per ",
    value_lag_bin_kyr,
    "-kyr lag bin; black line and dark grey band, decay corrected for the ",
    "reproducibility of the matrices (lags of ",
    value_min_separation_kyr,
    " kyr or more, 95% bootstrap interval); dotted line, decay without that ",
    "correction. Points and null are not corrected. Text: loss of ",
    "corrected similarity per kyr, averaged over lags of ",
    text_loss_window,
    " kyr. ",
    "B: share of pairs above the 97.5th percentile of their own null; ",
    "dashed line, the 2.5% expected by chance. ",
    text_identifiability_rule
  )

vec_slice_set_captions <-
  base::c(
    all_fitted = stringr::str_c(
      "All fitted slices, without a covariance penalty or with a ridge ",
      "penalty (mostly slices older than 12 cal ka BP). "
    ),
    unpenalised = "Slices without a covariance penalty only. "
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
      data_curve_corrected_figure <-
        data_curve_corrected_plot |>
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
          .data[["similarity_scale"]] == "ceiling_corrected",
          .data[["method"]] == method_main,
          .data[["slice_set"]] == .x
        )

      text_unidentifiable <-
        if (
          base::nrow(data_unidentifiable_figure) > 0L
        ) {
          stringr::str_c(
            " Half-life not identifiable: ",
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

      text_slice_set <-
        purrr::chuck(vec_slice_set_captions, .x)

      base::list(
        pairs = data_pairs_figure,
        curve = dplyr::bind_rows(
          ceiling_corrected = data_curve_corrected_figure,
          uncorrected = data_curve_figure,
          .id = "similarity_scale"
        ),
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
          data_curve = data_curve_corrected_figure,
          data_curve_secondary = data_curve_figure,
          data_null_by_separation = data_null_figure,
          facet_column = "continent_id",
          vec_facet_labels = vec_continent_labels,
          separation_divisor = 1000,
          separation_label = "Lag between time slices (kyr)",
          base_size = 8
        ) +
        ggplot2::geom_text(
          data = dplyr::filter(
            data_loss_plot,
            .data[["method"]] == method_main,
            .data[["slice_set"]] == .x
          ),
          mapping = ggplot2::aes(
            x = Inf,
            y = Inf,
            label = .data[["label"]]
          ),
          inherit.aes = FALSE,
          hjust = 1.03,
          vjust = 1.6,
          size = 2.6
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
            string = stringr::str_c(
              text_shared_sites,
              text_slice_set,
              text_caption_main,
              text_unidentifiable
            ),
            width = 150
          )
        )

      cowplot::plot_grid(
        plot_decay,
        plot_exceedance,
        labels = base::c("A", "B"),
        ncol = 1L,
        rel_heights = base::c(1.15, 1),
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
  dplyr::filter(
    .data[["similarity_scale"]] == "uncorrected",
    .data[["slice_set"]] == "unpenalised"
  )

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
        text_shared_sites,
        "Slices without a covariance penalty, similarity not corrected for ",
        "reproducibility. Points: mean similarity per ",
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
