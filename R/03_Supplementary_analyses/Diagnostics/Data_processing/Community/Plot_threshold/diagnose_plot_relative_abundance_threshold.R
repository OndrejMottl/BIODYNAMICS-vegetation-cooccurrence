#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#   Diagnose relative-abundance thresholds for plot records
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Diagnostic for the choice of minimal_relative_abundance_plots, the
#   minimum relative abundance of a taxon in a vegetation plot.
# For each continental window of spatial_grid.csv, it builds the modern
#   community data on VegVault 2.0.0 up to data_community_classified
#   (plot values as relative abundance per plot) in temporary stores,
#   resolves genus and family with the pipeline's per-resolution step
#   (resolve_modern_community_resolution(), from the Plantae records),
#   then applies the community filter chain of the modern pipelines at
#   each candidate threshold:
#   the minimum-proportion filter, the minimum core and sample counts,
#   and the top-taxa selection. It reports the records and plots the
#   threshold removes, the taxa left after the core and sample filters,
#   and the size of the resulting plot-by-taxon matrix. Threshold 0 is
#   the reference: the filter removes nothing.
# The functional-type resolution is not included: its classification
#   itself depends on the threshold through the group-count selection.
# Inputs: Data/Input/VegVault.sqlite (read-only, through the pipeline),
#   the profile project_modern_spatial_continental, and the continental
#   rows of Data/Input/spatial_grid.csv.
# Temporary stores: Data/Temp/plot_threshold/stores/<continent>/
#   pipeline_modern_spatial_resolution. Run with the argument "no_build"
#   to reuse them without rebuilding.
# Outputs (Documentation/Reports/Model_evaluation/
#   plot_relative_abundance_threshold_2026-11/):
#   - plot_threshold_filter_effects.csv
#   - plot_relative_abundance_summary.csv


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

Sys.setenv(R_CONFIG_ACTIVE = "project_modern_spatial_continental")

suppressMessages(
  suppressWarnings(
    source(
      here::here("R/___setup_project___.R")
    )
  )
)

flag_build_stores <-
  !"no_build" %in% base::commandArgs(trailingOnly = TRUE)

vec_continents <-
  base::c("europe", "america", "asia")

vec_resolutions <-
  base::c("genus", "family")

vec_thresholds <-
  base::c(0, 0.001, 0.0025, 0.005, 0.01)

dir_stores <-
  here::here("Data/Temp/plot_threshold/stores")

dir_output <-
  here::here(
    "Documentation/Reports/Model_evaluation",
    "plot_relative_abundance_threshold_2026-11"
  )

base::dir.create(dir_output, recursive = TRUE, showWarnings = FALSE)

min_n_cores <-
  load_active_config_value(c("data_processing", "min_n_cores"))

min_n_samples <-
  load_active_config_value(c("data_processing", "min_n_samples"))

number_of_taxa <-
  load_active_config_value(c("data_processing", "number_of_taxa"))


#----------------------------------------------------------#
# 1. Build the community data in temporary stores -----
#----------------------------------------------------------#

# The store path ends in <continent>/<pipeline>, from which the pipeline
#   resolves its spatial unit (resolve_scale_id_from_store())
vec_store_paths <-
  vec_continents |>
  rlang::set_names() |>
  purrr::map_chr(
    .f = ~ base::file.path(
      dir_stores,
      .x,
      "pipeline_modern_spatial_resolution"
    )
  )

if (
  base::isTRUE(flag_build_stores)
) {
  purrr::walk(
    .x = vec_store_paths,
    .f = ~ targets::tar_make(
      names = base::c(
        "data_community_plantae",
        "data_community_classified",
        "data_combined_classification_table"
      ),
      script = here::here(
        "R/Pipelines/pipeline_modern_spatial_resolution.R"
      ),
      store = .x
    )
  )
}


#----------------------------------------------------------#
# 2. Apply the filter chain at each threshold -----
#----------------------------------------------------------#

data_combinations <-
  tidyr::expand_grid(
    continent = vec_continents,
    resolution = vec_resolutions
  )

# The per-resolution step of the pipeline: taxonomic resolutions are
#   classified from the Plantae records with their original names
list_community_by_resolution <-
  purrr::map2(
    .x = data_combinations[["continent"]],
    .y = data_combinations[["resolution"]],
    .f = ~ resolve_modern_community_resolution(
      resolution_id = .y,
      data_community_plantae = targets::tar_read_raw(
        name = "data_community_plantae",
        store = vec_store_paths[[.x]]
      ),
      data_community_classified = targets::tar_read_raw(
        name = "data_community_classified",
        store = vec_store_paths[[.x]]
      ),
      data_combined_classification_table = targets::tar_read_raw(
        name = "data_combined_classification_table",
        store = vec_store_paths[[.x]]
      ),
      file_functional_type_classification_modern = NA_character_
    )
  )

data_filter_effects <-
  tidyr::expand_grid(
    index_combination = base::seq_len(base::nrow(data_combinations)),
    threshold = vec_thresholds
  ) |>
  purrr::pmap(
    .f = ~ {
      data_community <-
        list_community_by_resolution[[..1]]

      data_rare_filtered <-
        filter_community_by_minimum_proportion(
          data_community = data_community,
          minimum_proportion = ..2
        )

      data_filtered_samples <-
        data_rare_filtered |>
        filter_community_by_minimum_core_count(
          minimum_core_count = min_n_cores
        ) |>
        filter_community_by_minimum_sample_count(
          minimum_sample_count = min_n_samples
        )

      data_analysis_subset <-
        select_top_taxa_by_group_occurrence(
          data_community = data_filtered_samples,
          maximum_taxon_count = number_of_taxa
        )

      # A plot is changed when the threshold removes at least one of its
      #   records, and emptied when it removes all of them
      vec_plot_records_before <-
        base::table(data_community[["dataset_name"]])

      vec_plot_records_after <-
        base::table(data_rare_filtered[["dataset_name"]])

      vec_plots_kept <-
        base::names(vec_plot_records_after)

      n_plots_changed <-
        base::sum(
          vec_plot_records_before[vec_plots_kept] !=
            vec_plot_records_after[vec_plots_kept]
        ) +
        base::length(vec_plot_records_before) - base::length(vec_plots_kept)

      tibble::tibble(
        continent = data_combinations[["continent"]][[..1]],
        resolution = data_combinations[["resolution"]][[..1]],
        threshold = ..2,
        n_records = base::nrow(data_community),
        n_records_removed =
          base::nrow(data_community) - base::nrow(data_rare_filtered),
        n_plots = base::length(vec_plot_records_before),
        n_plots_changed = n_plots_changed,
        n_plots_emptied =
          base::length(vec_plot_records_before) - base::length(vec_plots_kept),
        n_taxa = dplyr::n_distinct(data_community[["taxon"]]),
        n_taxa_after_filters =
          dplyr::n_distinct(data_filtered_samples[["taxon"]]),
        n_plots_matrix =
          dplyr::n_distinct(data_analysis_subset[["dataset_name"]]),
        n_taxa_matrix =
          dplyr::n_distinct(data_analysis_subset[["taxon"]])
      )
    }
  ) |>
  purrr::list_rbind()

# Changes against threshold 0, at which the filter removes nothing
data_filter_effects_compared <-
  data_filter_effects |>
  dplyr::mutate(
    pct_records_removed =
      100 * .data[["n_records_removed"]] / .data[["n_records"]],
    pct_plots_changed =
      100 * .data[["n_plots_changed"]] / .data[["n_plots"]],
    n_taxa_lost_after_filters =
      .data[["n_taxa_after_filters"]][.data[["threshold"]] == 0] -
      .data[["n_taxa_after_filters"]],
    n_plots_matrix_lost =
      .data[["n_plots_matrix"]][.data[["threshold"]] == 0] -
      .data[["n_plots_matrix"]],
    .by = base::c("continent", "resolution")
  )

# Distribution of plot values after the conversion, at genus resolution
data_relative_abundance_summary <-
  data_combinations |>
  dplyr::mutate(index_combination = dplyr::row_number()) |>
  dplyr::filter(.data[["resolution"]] == "genus") |>
  dplyr::pull("index_combination") |>
  purrr::map(
    .f = ~ {
      data_community <-
        list_community_by_resolution[[.x]]

      vec_taxa_per_plot <-
        base::table(data_community[["dataset_name"]])

      # The plot total includes taxa that the Plantae filter and the
      #   classification remove, so the classified values of a plot sum
      #   to its share of classified plant taxa
      vec_classified_share <-
        data_community |>
        dplyr::summarise(
          total = base::sum(.data[["value"]]),
          .by = "dataset_name"
        ) |>
        dplyr::pull("total")

      vec_quantiles <-
        stats::quantile(
          data_community[["value"]],
          probs = base::c(0.05, 0.25, 0.5)
        )

      tibble::tibble(
        continent = data_combinations[["continent"]][[.x]],
        n_plots = base::length(vec_taxa_per_plot),
        median_genera_per_plot = stats::median(vec_taxa_per_plot),
        median_classified_share = stats::median(vec_classified_share),
        n_plots_classified_share_below_0_9 =
          base::sum(vec_classified_share < 0.9),
        relative_abundance_lwr_90 = vec_quantiles[[1L]],
        relative_abundance_lwr_50 = vec_quantiles[[2L]],
        relative_abundance_median = vec_quantiles[[3L]]
      )
    }
  ) |>
  purrr::list_rbind()


#----------------------------------------------------------#
# 3. Write the results -----
#----------------------------------------------------------#

readr::write_csv(
  x = data_filter_effects_compared,
  file = base::file.path(dir_output, "plot_threshold_filter_effects.csv")
)

readr::write_csv(
  x = data_relative_abundance_summary,
  file = base::file.path(dir_output, "plot_relative_abundance_summary.csv")
)


#----------------------------------------------------------#
# 4. Checks -----
#----------------------------------------------------------#

# At threshold 0 the minimum-proportion filter must remove nothing
data_reference <-
  data_filter_effects_compared |>
  dplyr::filter(.data[["threshold"]] == 0)

assertthat::assert_that(
  base::all(data_reference[["n_records_removed"]] == 0L),
  msg = "At threshold 0 the filter must not remove any record."
)

# The classified values of a plot sum to at most one (relative abundance
#   is computed before the Plantae filter and the classification)
vec_plot_totals <-
  list_community_by_resolution |>
  purrr::map(
    .f = ~ .x |>
      dplyr::summarise(
        total = base::sum(.data[["value"]]),
        .by = "dataset_name"
      ) |>
      dplyr::pull("total")
  ) |>
  purrr::list_c()

assertthat::assert_that(
  base::all(vec_plot_totals > 0),
  base::all(vec_plot_totals <= 1 + 1e-8),
  msg = "The classified values of every plot must sum to between 0 and 1."
)

cli::cli_inform(
  c(
    "v" = "Threshold diagnostics written.",
    "i" = "{.path {dir_output}}"
  )
)
