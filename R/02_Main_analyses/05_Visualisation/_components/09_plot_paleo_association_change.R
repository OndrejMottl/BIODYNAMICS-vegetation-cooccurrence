#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#        Plot the speed of change of plant associations
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Draws the main figure of the change of plant associations: the similarity
#   retained with increasing lag (A), and the speed of change from 1 to
#   11 cal ka BP (B). Both compare refits on groups of sites that share no
#   site. The speeds of the two parts of the period are in the table only,
#   because their comparison failed its check on invented data (see the
#   folder Association_change_checks): the older part looks too fast.
# Workflow contract:
#   Run after synthesis component 07_analyse_paleo_association_change.R.
#   Reads its latest tables only and opens no stores. Writes one figure as
#   PDF, TIFF and PNG plus the exact CSV data of the figure.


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

base::c(path_output_figures, path_output_tables) |>
  purrr::walk(
    .f = ~ base::dir.create(
      path = .x,
      showWarnings = FALSE,
      recursive = TRUE
    )
  )

graphical_options <-
  load_active_config_value(value = "graphical")

config_manuscript <-
  resolve_manuscript_graphical_options(graphical_options = graphical_options)

tag_date <-
  base::format(base::Sys.Date(), "%Y-%m-%d")

figure_id <- "paleo_association_change"


#----------------------------------------------------------#
# 1. Load the tables of the main analysis -----
#----------------------------------------------------------#

list_tables <-
  base::c(
    change = "paleo_association_change",
    retained = "paleo_association_change_retained"
  ) |>
  purrr::map(
    .f = ~ resolve_latest_dated_file_path(
      file_name_base = .x,
      path_directory = here::here("Outputs/Tables"),
      file_extension = "csv"
    ) |>
      readr::read_csv(show_col_types = FALSE) |>
      dplyr::filter(.data[["analysis_role"]] == "main")
  )

validate_manuscript_plot_data(
  data_plot = purrr::chuck(list_tables, "retained"),
  required_columns = base::c(
    "continent_id",
    "lag_years",
    "estimate",
    "lwr_95",
    "upr_95"
  )
)

validate_manuscript_plot_data(
  data_plot = purrr::chuck(list_tables, "change"),
  required_columns = base::c(
    "continent_id",
    "measure",
    "estimate",
    "lwr_95",
    "upr_95",
    "age_min",
    "age_max",
    "lag_retained",
    "min_lag",
    "min_n_minority",
    "n_regions"
  )
)


#----------------------------------------------------------#
# 2. Build the figure -----
#----------------------------------------------------------#

# The settings of the analysis, read from its table.
list_settings <-
  purrr::chuck(list_tables, "change") |>
  dplyr::filter(!base::is.na(.data[["n_regions"]])) |>
  dplyr::distinct(
    .data[["age_min"]],
    .data[["age_max"]],
    .data[["lag_retained"]],
    .data[["min_lag"]],
    .data[["min_n_minority"]],
    .data[["n_regions"]]
  ) |>
  base::as.list()

assertthat::assert_that(
  base::all(purrr::map_int(list_settings, base::length) == 1L),
  msg = "The table of change must come from one set of settings."
)

vec_age_limits <-
  list_settings[base::c("age_min", "age_max")] |>
  purrr::map_dbl(.f = ~ .x / 1000)

vec_measure_labels <-
  base::c(
    speed = stringr::str_c(
      vec_age_limits[["age_min"]],
      "-",
      vec_age_limits[["age_max"]]
    )
  )

text_caption <-
  stringr::str_c(
    "Residual associations between genera, compared between two groups of ",
    "sites that share no site; genera with at least ",
    purrr::chuck(list_settings, "min_n_minority"),
    " presences and absences per group. A: similarity of time slices ",
    "relative to the agreement of the two groups about the same slice; ",
    "1 means no change; dotted line, the main measure (lag of ",
    purrr::chuck(list_settings, "lag_retained") / 1000,
    " kyr). B: loss rate of similarity per kyr on lags of ",
    purrr::chuck(list_settings, "min_lag") / 1000,
    " kyr or more; 0 means no change. Bands and bars: 95% intervals from ",
    "leaving out ",
    purrr::chuck(list_settings, "n_regions"),
    " regions of sites in turn."
  ) |>
  stringr::str_wrap(width = 135)

plot_change <-
  plot_association_change(
    data_retained = purrr::chuck(list_tables, "retained"),
    data_change = purrr::chuck(list_tables, "change"),
    vec_measure_labels = vec_measure_labels,
    vec_continent_labels = base::c(
      europe = "Europe",
      america = "North America"
    ),
    lag_marked = purrr::chuck(list_settings, "lag_retained"),
    caption = text_caption,
    base_size = 9
  )


#----------------------------------------------------------#
# 3. Save the figure and its data -----
#----------------------------------------------------------#

base::list(
  retained = purrr::chuck(list_tables, "retained"),
  speed = purrr::chuck(list_tables, "change") |>
    dplyr::filter(
      .data[["measure"]] %in% base::names(vec_measure_labels)
    )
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

vec_figure_files <-
  save_manuscript_figure(
    plot = plot_change +
      ggview::canvas(
        width = config_manuscript[["width"]],
        height = config_manuscript[["height"]],
        units = config_manuscript[["units"]],
        dpi = config_manuscript[["review_dpi"]],
        bg = graphical_options[["bg"]]
      ),
    file_base = base::file.path(
      path_output_figures,
      stringr::str_glue("{figure_id}_{tag_date}")
    ),
    graphical_options = graphical_options
  )

base::message(
  "Saved the figure of association change: ",
  stringr::str_c(vec_figure_files, collapse = ", ")
)
