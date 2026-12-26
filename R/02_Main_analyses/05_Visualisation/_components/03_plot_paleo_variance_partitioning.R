#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#         Plot paleo spatial variance partitioning
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Builds both paleo manuscript variance views from stage 04 synthesis. The
# retained Shapley composition splits shared fractions; the companion shows
# overlapping predictor-inclusive totals without dividing shared fractions.
# Models without a covariance penalty and with a ridge penalty have separate
# panels and summaries, because the association share depends on the penalty;
# units that keep the half-lasso fit of production are left out.
# Workflow contract:
#   Run after paleo spatial synthesis publishes unit and summary tables.
#   Reads and validates plot-ready tables without opening target stores.
#   Writes both figures as PDF, TIFF, and PNG plus their exact CSV data.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

base::source(
  here::here("R/___setup_project___.R")
)

path_output_figures <-
  here::here("Outputs/Figures/Spatial")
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
# 1. Load and prepare synthesis data -----
#----------------------------------------------------------#

file_paleo_unit <-
  resolve_latest_dated_file_path(
    file_name_base = "paleo_patterns_unit",
    path_directory = here::here("Outputs/Tables"),
    file_extension = "csv"
  )
data_paleo_unit <-
  readr::read_csv(
    file_paleo_unit,
    show_col_types = FALSE
  )

data_paleo_plot <-
  prepare_spatial_variance_plot_data(
    data_unit = data_paleo_unit,
    vec_scale_levels = base::c("continental", "regional", "local"),
    vec_resolution_labels = base::c(
      genus = "Genus",
      family = "Family",
      functional_type = "Functional type"
    ),
    percentage_source_column = "R2_Nagelkerke_percentage",
    scale_source_to_percentage = FALSE
  ) |>
  prepare_spatial_variance_penalty_panels() |>
  dplyr::mutate(
    component_label = dplyr::recode(
      .data[["component_label"]],
      Abiotic = "Climate",
      .default = .data[["component_label"]]
    )
  )
data_paleo_component_summary <-
  summarise_spatial_variance_stack(
    data_plot = data_paleo_plot,
    vec_component_levels = base::c(
      "Biotic co-occurrence",
      "Climate",
      "Spatial",
      "Unexplained"
    )
  )
data_paleo_biotic_summary <-
  summarise_spatial_biotic_component(data_paleo_plot)

data_paleo_predictor_inclusive_plot <-
  prepare_spatial_variance_plot_data(
    data_unit = data_paleo_unit,
    vec_scale_levels = base::c("continental", "regional", "local"),
    vec_resolution_labels = base::c(
      genus = "Genus",
      family = "Family",
      functional_type = "Functional type"
    ),
    percentage_source_column =
      "R2_Nagelkerke_predictor_inclusive_percentage",
    scale_source_to_percentage = FALSE,
    sum_over_100_action = "ignore"
  ) |>
  prepare_spatial_variance_penalty_panels() |>
  dplyr::mutate(
    component_label = dplyr::recode(
      .data$component_label,
      Abiotic = "Climate",
      .default = .data$component_label
    ),
    component_label = base::factor(
      .data$component_label,
      levels = base::c(
        "Climate",
        "Biotic co-occurrence",
        "Spatial"
      )
    )
  )
data_paleo_predictor_inclusive_summary <-
  summarise_spatial_predictor_inclusive_variance(
    data_plot = data_paleo_predictor_inclusive_plot
  )

readr::write_csv(
  data_paleo_plot,
  base::file.path(
    path_output_tables,
    stringr::str_glue("paleo_variance_partitioning_unit_{tag_date}.csv")
  )
)
readr::write_csv(
  data_paleo_component_summary,
  base::file.path(
    path_output_tables,
    stringr::str_glue("paleo_variance_partitioning_components_{tag_date}.csv")
  )
)
readr::write_csv(
  data_paleo_biotic_summary,
  base::file.path(
    path_output_tables,
    stringr::str_glue("paleo_variance_partitioning_associations_{tag_date}.csv")
  )
)

readr::write_csv(
  data_paleo_predictor_inclusive_plot,
  base::file.path(
    path_output_tables,
    stringr::str_glue(
      "paleo_variance_partitioning_predictor_inclusive_unit_{tag_date}.csv"
    )
  )
)
readr::write_csv(
  data_paleo_predictor_inclusive_summary,
  base::file.path(
    path_output_tables,
    stringr::str_glue(
      "paleo_variance_partitioning_predictor_inclusive_summary_",
      "{tag_date}.csv"
    )
  )
)


#----------------------------------------------------------#
# 2. Build and save manuscript figures -----
#----------------------------------------------------------#

text_caption_penalty <-
  stringr::str_c(
    "Panels: covariance penalty of the model. Ridge shrinks associations, ",
    "so shares are comparable within a panel, not between the two penalty ",
    "forms."
  )

fig_paleo_variance <-
  cowplot::plot_grid(
    plot_manuscript_spatial_variance(
      data_plot = data_paleo_plot,
      data_component_summary = data_paleo_component_summary,
      data_biotic_summary = data_paleo_biotic_summary
    ),
    cowplot::ggdraw() +
      cowplot::draw_label(
        label = stringr::str_wrap(string = text_caption_penalty, width = 130),
        size = 7,
        colour = "grey30"
      ),
    ncol = 1L,
    rel_heights = base::c(1, 0.05)
  ) +
  ggview::canvas(
    width = config_manuscript[["width"]],
    height = config_manuscript[["height"]],
    units = config_manuscript[["units"]],
    dpi = config_manuscript[["review_dpi"]],
    bg = graphical_options[["bg"]]
  )
file_figure_base <-
  base::file.path(
    path_output_figures,
    stringr::str_glue("paleo_variance_partitioning_{tag_date}")
  )
vec_figure_files <-
  save_manuscript_figure(
    plot = fig_paleo_variance,
    file_base = file_figure_base,
    graphical_options = graphical_options
  )

fig_paleo_predictor_inclusive <-
  plot_manuscript_predictor_inclusive_variance(
    data_plot = data_paleo_predictor_inclusive_plot,
    data_summary = data_paleo_predictor_inclusive_summary
  ) +
  ggplot2::labs(
    caption = stringr::str_wrap(
      string = stringr::str_c(
        text_caption_penalty,
        " Shared fractions contribute in full to every relevant predictor ",
        "domain; domain percentages overlap and need not sum to 100%."
      ),
      width = 130
    )
  ) +
  ggview::canvas(
    width = config_manuscript[["width"]],
    height = config_manuscript[["height"]],
    units = config_manuscript[["units"]],
    dpi = config_manuscript[["review_dpi"]],
    bg = graphical_options[["bg"]]
  )
file_predictor_inclusive_figure_base <-
  base::file.path(
    path_output_figures,
    stringr::str_glue(
      "paleo_variance_partitioning_predictor_inclusive_{tag_date}"
    )
  )
vec_predictor_inclusive_figure_files <-
  save_manuscript_figure(
    plot = fig_paleo_predictor_inclusive,
    file_base = file_predictor_inclusive_figure_base,
    graphical_options = graphical_options
  )

base::message(
  "Saved paleo variance partitioning: ",
  stringr::str_c(vec_figure_files, collapse = ", ")
)
base::message(
  "Saved paleo predictor-inclusive variance: ",
  stringr::str_c(
    vec_predictor_inclusive_figure_files,
    collapse = ", "
  )
)
