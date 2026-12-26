#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#           Plot paleo temporal trajectories
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Converts predictor-inclusive temporal variance, modularity, and sample
# density into one static manuscript figure. Missing time slices are inserted
# explicitly, preventing lines from bridging unsupported intervals. Slices
# whose model has a ridge covariance penalty are shaded, and the lines of the
# variance components are broken where the penalty form changes, because the
# shares depend on it.
# Workflow contract:
#   Run after paleo temporal synthesis publishes results and density tables.
#   Reads plot-ready tables, preserves unsupported gaps, and opens no stores.
#   Writes one predictor-inclusive figure as PDF, TIFF, and PNG plus its exact
#   CSV data.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

base::source(
  here::here("R/___setup_project___.R")
)

path_output_figures <-
  here::here("Outputs/Figures/Temporal_continents")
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


#----------------------------------------------------------#
# 1. Load temporal synthesis -----
#----------------------------------------------------------#

file_temporal_unit <-
  resolve_latest_dated_file_path(
    file_name_base = "paleo_temporal_patterns_unit",
    path_directory = here::here("Outputs/Tables"),
    file_extension = "csv"
  )
file_temporal_density <-
  resolve_latest_dated_file_path(
    file_name_base = "paleo_temporal_density",
    path_directory = here::here("Outputs/Tables"),
    file_extension = "csv"
  )

data_temporal_unit <-
  readr::read_csv(
    file_temporal_unit,
    show_col_types = FALSE
  )
data_temporal_density <-
  readr::read_csv(
    file_temporal_density,
    show_col_types = FALSE
  )

validate_manuscript_plot_data(
  data_plot = data_temporal_unit,
  required_columns = base::c(
    "continent_id",
    "scale",
    "scale_id",
    "resolution_id",
    "age",
    "result_type",
    "series",
    "value",
    "availability_status"
  )
)
validate_manuscript_plot_data(
  data_plot = data_temporal_density,
  required_columns = base::c(
    "continent_id",
    "scale",
    "scale_id",
    "resolution_id",
    "age",
    "n_samples",
    "n_locations",
    "availability_status",
    "coverage_category",
    "penalty_form"
  )
)


#----------------------------------------------------------#
# 2. Complete trajectories across supported slices -----
#----------------------------------------------------------#

vec_continent_levels <-
  base::c("america", "europe", "asia")
vec_continent_labels <-
  base::c(
    america = "North America",
    europe = "Europe",
    asia = "Northern Asia"
  )
vec_component_levels <-
  base::c("Spatial", "Abiotic", "Associations")
vec_component_labels <-
  base::c(
    Spatial = "Spatial",
    Abiotic = "Climate",
    Associations = "Biotic co-occurrence"
  )
# Slices with a model fitted without their own cross-validation (coverage
#   category "low") are drawn hollow with dashed connections; slices without
#   a model leave gaps.
vec_coverage_levels <-
  base::c("Good or excellent", "Low")

data_temporal_components_observed <-
  data_temporal_unit |>
  dplyr::filter(
    .data$result_type ==
      "predictor_inclusive_variance_component",
    .data$series %in% vec_component_levels
  ) |>
  dplyr::mutate(
    series_label = base::unname(vec_component_labels[.data$series])
  )

data_temporal_components <-
  data_temporal_density |>
  dplyr::distinct(
    .data$continent_id,
    .data$age,
    .data$availability_status,
    .data[["coverage_category"]],
    .data[["penalty_form"]]
  ) |>
  tidyr::crossing(series = vec_component_levels) |>
  dplyr::left_join(
    data_temporal_components_observed |>
      dplyr::select(
        "continent_id",
        "age",
        "series",
        "value"
      ),
    by = dplyr::join_by(continent_id, age, series),
    multiple = "error"
  ) |>
  dplyr::mutate(
    # Slices that cannot support a model are left as gaps, also when one of
    #   their low-coverage targets failed after the variance partition.
    value = dplyr::if_else(
      .data[["coverage_category"]] %in% "not_possible",
      NA_real_,
      .data[["value"]]
    ),
    series_label = base::unname(vec_component_labels[.data$series]),
    continent_id = base::factor(
      .data$continent_id,
      levels = vec_continent_levels
    ),
    coverage_band = dplyr::case_when(
      .data[["coverage_category"]] == "low" ~ "Low",
      .data[["coverage_category"]] %in% base::c("good", "excellent") ~
        "Good or excellent",
      .default = NA_character_
    ) |>
      base::factor(levels = vec_coverage_levels)
  )

# Every slice with a result must carry its coverage category; stores built
#   before the low-coverage targets existed have none.
n_results_without_category <-
  data_temporal_components |>
  dplyr::filter(
    !base::is.na(.data[["value"]]),
    base::is.na(.data[["coverage_category"]])
  ) |>
  base::nrow()

if (
  n_results_without_category > 0L
) {
  cli::cli_abort(
    stringr::str_c(
      "{n_results_without_category} temporal result(s) lack a coverage ",
      "category. Build the low-coverage targets and rerun Stage 04."
    )
  )
}

# Runs of consecutive slices whose model has a ridge covariance penalty,
#   shaded behind the variance components.
value_age_step <-
  data_temporal_density |>
  dplyr::distinct(.data[["age"]]) |>
  dplyr::arrange(.data[["age"]]) |>
  dplyr::pull("age") |>
  base::diff() |>
  base::min()

data_temporal_ridge_runs <-
  data_temporal_components |>
  dplyr::distinct(
    .data[["continent_id"]],
    .data[["age"]],
    .data[["penalty_form"]]
  ) |>
  dplyr::arrange(.data[["continent_id"]], .data[["age"]]) |>
  dplyr::mutate(
    run_id = dplyr::consecutive_id(.data[["penalty_form"]]),
    .by = "continent_id"
  ) |>
  dplyr::filter(.data[["penalty_form"]] %in% "ridge") |>
  dplyr::summarise(
    age_min = base::min(.data[["age"]]) - value_age_step / 2,
    age_max = base::max(.data[["age"]]) + value_age_step / 2,
    .by = base::c("continent_id", "run_id")
  )

# Segments between consecutive slices; a segment touching a low-coverage
#   slice is dashed, and a slice without a value or a change of the
#   penalty form breaks the line.
data_temporal_components_segments <-
  data_temporal_components |>
  dplyr::arrange(.data[["age"]]) |>
  dplyr::mutate(
    age_next = dplyr::lead(.data[["age"]]),
    value_next = dplyr::lead(.data[["value"]]),
    penalty_form_next = dplyr::lead(.data[["penalty_form"]]),
    coverage_band_next = dplyr::lead(.data[["coverage_band"]]),
    .by = base::c("continent_id", "series")
  ) |>
  dplyr::filter(
    !base::is.na(.data[["value"]]),
    !base::is.na(.data[["value_next"]]),
    .data[["penalty_form"]] == .data[["penalty_form_next"]]
  ) |>
  dplyr::mutate(
    segment_coverage = dplyr::if_else(
      .data[["coverage_band"]] %in% "Low" |
        .data[["coverage_band_next"]] %in% "Low",
      "Low",
      "Good or excellent"
    ) |>
      base::factor(levels = vec_coverage_levels)
  )

data_temporal_modularity_observed <-
  data_temporal_unit |>
  dplyr::filter(
    .data$result_type == "network_metric",
    .data$series == "modularity Q"
  ) |>
  dplyr::select(
    "continent_id",
    "age",
    modularity_q = "value"
  )
data_temporal_modularity <-
  data_temporal_density |>
  dplyr::distinct(
    .data$continent_id,
    .data$age,
    .data$availability_status,
    .data[["coverage_category"]]
  ) |>
  dplyr::left_join(
    data_temporal_modularity_observed,
    by = dplyr::join_by(continent_id, age),
    multiple = "error"
  ) |>
  dplyr::mutate(
    # Network metrics come from the data, not the model; slices that cannot
    #   support a model are left as gaps.
    modularity_q = dplyr::if_else(
      .data[["coverage_category"]] %in% "not_possible",
      NA_real_,
      .data[["modularity_q"]]
    ),
    continent_id = base::factor(
      .data$continent_id,
      levels = vec_continent_levels
    ),
    coverage_band = dplyr::case_when(
      .data[["coverage_category"]] == "low" ~ "Low",
      .data[["coverage_category"]] %in% base::c("good", "excellent") ~
        "Good or excellent",
      .default = NA_character_
    ) |>
      base::factor(levels = vec_coverage_levels)
  )

data_temporal_modularity_segments <-
  data_temporal_modularity |>
  dplyr::arrange(.data[["age"]]) |>
  dplyr::mutate(
    age_next = dplyr::lead(.data[["age"]]),
    modularity_q_next = dplyr::lead(.data[["modularity_q"]]),
    coverage_band_next = dplyr::lead(.data[["coverage_band"]]),
    .by = "continent_id"
  ) |>
  dplyr::filter(
    !base::is.na(.data[["modularity_q"]]),
    !base::is.na(.data[["modularity_q_next"]])
  ) |>
  dplyr::mutate(
    segment_coverage = dplyr::if_else(
      .data[["coverage_band"]] %in% "Low" |
        .data[["coverage_band_next"]] %in% "Low",
      "Low",
      "Good or excellent"
    ) |>
      base::factor(levels = vec_coverage_levels)
  )

data_temporal_density_plot <-
  data_temporal_density |>
  dplyr::mutate(
    continent_id = base::factor(
      .data$continent_id,
      levels = vec_continent_levels
    ),
    density_band = "Samples"
  )

readr::write_csv(
  data_temporal_components,
  base::file.path(
    path_output_tables,
    stringr::str_glue(
      "paleo_temporal_trajectories_predictor_inclusive_components_",
      "{tag_date}.csv"
    )
  )
)
readr::write_csv(
  data_temporal_modularity,
  base::file.path(
    path_output_tables,
    stringr::str_glue(
      "paleo_temporal_trajectories_modularity_{tag_date}.csv"
    )
  )
)
readr::write_csv(
  data_temporal_density_plot,
  base::file.path(
    path_output_tables,
    stringr::str_glue(
      "paleo_temporal_trajectories_density_{tag_date}.csv"
    )
  )
)


#----------------------------------------------------------#
# 3. Build static trajectory panels -----
#----------------------------------------------------------#

vec_component_colours <-
  build_manuscript_palette("variance_component")
vec_temporal_colours <-
  vec_component_colours[
    base::c("Spatial", "Climate", "Biotic co-occurrence")
  ]

# The tiles of panel C reach half a slice beyond the oldest and youngest
#   ages; every panel takes these limits, so the age axes line up.
vec_age_slices <-
  data_temporal_density_plot[["age"]] |>
  base::unique() |>
  base::sort()
vec_age_limits <-
  base::range(vec_age_slices) +
  base::c(-0.5, 0.5) * base::min(base::diff(vec_age_slices))

plot_components <-
  data_temporal_components |>
  ggplot2::ggplot(
    mapping = ggplot2::aes(
      x = .data$age,
      y = .data$value,
      colour = .data$series_label,
      group = .data$series_label
    )
  ) +
  ggplot2::facet_wrap(
    ggplot2::vars(.data$continent_id),
    nrow = 1L,
    labeller = ggplot2::as_labeller(vec_continent_labels)
  ) +
  ggplot2::scale_x_reverse() +
  ggplot2::expand_limits(x = vec_age_limits) +
  ggplot2::scale_y_continuous(
    limits = base::c(0, 100),
    labels = scales::label_number(suffix = "%")
  ) +
  ggplot2::scale_colour_manual(
    values = vec_temporal_colours,
    name = "Predictor domain"
  ) +
  ggplot2::scale_linetype_manual(
    values = base::c(
      "Good or excellent" = "solid",
      "Low" = "dashed"
    ),
    name = "Data coverage",
    drop = FALSE
  ) +
  ggplot2::scale_shape_manual(
    values = base::c(
      "Good or excellent" = 16,
      "Low" = 1
    ),
    name = "Data coverage",
    drop = FALSE,
    na.translate = FALSE
  ) +
  ggplot2::labs(
    x = NULL,
    y = "Predictor-inclusive explained variation",
    caption = stringr::str_wrap(
      string = stringr::str_c(
        "Grey bands: slices whose model has a ridge covariance penalty; the ",
        "other models have none. The biotic share depends on the penalty, ",
        "so lines are broken where it changes: the step near 12 cal ka BP ",
        "follows the penalty and is not evidence of a change in time. ",
        "Shared fractions contribute in full to every relevant predictor ",
        "domain; domain percentages overlap and need not sum to 100%."
      ),
      width = 150
    )
  ) +
  build_manuscript_theme(base_size = 8) +
  ggplot2::theme(
    legend.position = "top",
    panel.grid.minor = ggplot2::element_blank()
  ) +
  ggplot2::geom_rect(
    data = data_temporal_ridge_runs,
    mapping = ggplot2::aes(
      xmin = .data[["age_min"]],
      xmax = .data[["age_max"]],
      ymin = -Inf,
      ymax = Inf
    ),
    fill = "grey88",
    inherit.aes = FALSE
  ) +
  ggplot2::geom_segment(
    data = data_temporal_components_segments,
    mapping = ggplot2::aes(
      xend = .data[["age_next"]],
      yend = .data[["value_next"]],
      linetype = .data[["segment_coverage"]]
    ),
    linewidth = 0.65,
    na.rm = TRUE
  ) +
  ggplot2::geom_point(
    mapping = ggplot2::aes(shape = .data[["coverage_band"]]),
    size = 1.1,
    na.rm = TRUE
  )

plot_modularity <-
  data_temporal_modularity |>
  ggplot2::ggplot(
    mapping = ggplot2::aes(
      x = .data$age,
      y = .data$modularity_q
    )
  ) +
  ggplot2::facet_wrap(
    ggplot2::vars(.data$continent_id),
    nrow = 1L,
    labeller = ggplot2::as_labeller(vec_continent_labels)
  ) +
  ggplot2::scale_x_reverse() +
  ggplot2::expand_limits(x = vec_age_limits) +
  ggplot2::scale_y_continuous(
    limits = base::c(0, 1)
  ) +
  ggplot2::scale_linetype_manual(
    values = base::c(
      "Good or excellent" = "solid",
      "Low" = "dashed"
    ),
    drop = FALSE
  ) +
  ggplot2::scale_shape_manual(
    values = base::c(
      "Good or excellent" = 16,
      "Low" = 1
    ),
    drop = FALSE,
    na.translate = FALSE
  ) +
  ggplot2::labs(
    x = NULL,
    y = "Network modularity Q"
  ) +
  build_manuscript_theme(base_size = 8) +
  ggplot2::theme(legend.position = "none") +
  ggplot2::geom_segment(
    data = data_temporal_modularity_segments,
    mapping = ggplot2::aes(
      xend = .data[["age_next"]],
      yend = .data[["modularity_q_next"]],
      linetype = .data[["segment_coverage"]]
    ),
    colour = "#009E73",
    linewidth = 0.65,
    na.rm = TRUE
  ) +
  ggplot2::geom_point(
    mapping = ggplot2::aes(shape = .data[["coverage_band"]]),
    colour = "#009E73",
    size = 1.1,
    na.rm = TRUE
  )

plot_density <-
  data_temporal_density_plot |>
  ggplot2::ggplot(
    mapping = ggplot2::aes(
      x = .data$age,
      y = .data$density_band,
      fill = .data$n_samples
    )
  ) +
  ggplot2::facet_wrap(
    ggplot2::vars(.data$continent_id),
    nrow = 1L,
    labeller = ggplot2::as_labeller(vec_continent_labels)
  ) +
  ggplot2::scale_x_reverse() +
  ggplot2::expand_limits(x = vec_age_limits) +
  ggplot2::scale_y_discrete(
    limits = base::c("Samples", "Model status")
  ) +
  ggplot2::scale_fill_viridis_c(
    option = "B",
    trans = "sqrt",
    name = "Samples"
  ) +
  ggplot2::scale_shape_manual(
    values = base::c(
      expected_infeasible = 4,
      no_model = 0,
      unexpected_error = 8,
      not_built = 2,
      missing_model = 1,
      outside_window = 3
    ),
    breaks = base::c(
      "expected_infeasible",
      "no_model",
      "unexpected_error",
      "not_built",
      "missing_model",
      "outside_window"
    ),
    labels = base::c(
      "Expected infeasible",
      "No model (too little data)",
      "Unexpected model error",
      "Model not built",
      "Missing model",
      "Outside modelled window"
    ),
    name = "Model status",
    drop = FALSE
  ) +
  # A thin colour bar under its title keeps both legends within the figure
  #   width.
  ggplot2::guides(
    shape = ggplot2::guide_legend(order = 1L),
    fill = ggplot2::guide_colourbar(
      order = 2L,
      theme = ggplot2::theme(
        legend.title.position = "top",
        legend.key.width = grid::unit(30, "mm"),
        legend.key.height = grid::unit(2, "mm")
      )
    )
  ) +
  ggplot2::labs(
    x = "Age (cal yr BP)",
    y = NULL
  ) +
  build_manuscript_theme(base_size = 8) +
  ggplot2::theme(
    axis.text.y = ggplot2::element_blank(),
    axis.ticks.y = ggplot2::element_blank(),
    panel.grid = ggplot2::element_blank(),
    legend.position = "top",
    strip.text = ggplot2::element_blank(),
    strip.background = ggplot2::element_blank()
  ) +
  ggplot2::geom_tile(
    height = 0.85,
    colour = "white",
    linewidth = 0.15
  ) +
  ggplot2::geom_point(
    data = data_temporal_density_plot |>
      dplyr::filter(
        .data$availability_status != "available"
      ),
    # Status symbols sit in their own row above the tiles, where they stay
    #   legible whatever the tile colour.
    mapping = ggplot2::aes(
      y = "Model status",
      shape = .data$availability_status
    ),
    colour = "grey20",
    size = 1.2,
    stroke = 0.4
  )

fig_temporal <-
  cowplot::plot_grid(
    plot_components,
    plot_modularity,
    plot_density,
    labels = base::c("A", "B", "C"),
    ncol = 1L,
    rel_heights = base::c(1.25, 1, 0.8),
    align = "v"
  ) +
  ggview::canvas(
    width = config_manuscript[["width"]],
    height = config_manuscript[["height"]],
    units = config_manuscript[["units"]],
    dpi = config_manuscript[["review_dpi"]],
    bg = graphical_options[["bg"]]
  )


#----------------------------------------------------------#
# 4. Save manuscript outputs -----
#----------------------------------------------------------#

file_figure_base <-
  base::file.path(
    path_output_figures,
    stringr::str_glue(
      "paleo_temporal_trajectories_predictor_inclusive_{tag_date}"
    )
  )
vec_figure_files <-
  save_manuscript_figure(
    plot = fig_temporal,
    file_base = file_figure_base,
    graphical_options = graphical_options
  )

base::message(
  "Saved paleo predictor-inclusive temporal trajectories: ",
  stringr::str_c(vec_figure_files, collapse = ", ")
)
