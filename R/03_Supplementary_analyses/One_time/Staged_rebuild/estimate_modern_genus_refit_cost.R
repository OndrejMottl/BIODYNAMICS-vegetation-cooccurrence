#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#       Estimate the refit cost of the modern genus models
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Since each community resolution is classified from the original taxon
#   names and plot records are filtered by relative abundance, the modern
#   genus model matrices hold several times more genera than the published
#   October 2026 fits. This script estimates the GPU time of their refit:
#   1. the CZ trial store before and after the change: target runtimes by
#      resolution and component, and the genus counts;
#   2. per published modern genus unit: the genus counts and the October
#      runtimes of the refit chain (refit_cost_by_unit.csv);
#   3. the expected growth of each unit's matrix and three scaling
#      scenarios of runtime with matrix size (linear, the exponents
#      observed in CZ, and quadratic for final fits and partitions).
# Stores are only read. The CZ "before" store lies under Data/Temp, which is
#   disposable; the CSV outputs keep its numbers.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

base::source(
  file = "R/___setup_project___.R"
)

path_report <-
  here::here(
    "Documentation/Reports/Model_evaluation",
    "modern_genus_refit_cost_2026-12"
  )

base::dir.create(path_report, showWarnings = FALSE, recursive = TRUE)

path_refit_cost <-
  here::here(
    "Documentation/Reports/Model_evaluation",
    "stage_a_model_input_corrections_2026-11",
    "refit_cost_by_unit.csv"
  )

vec_cz_stores <-
  base::c(
    before = here::here(
      "Data/Temp/vegvault_2_migration/cz_stores_v1_trial_2026-11-26",
      "cz_modern/eu_r005_l014/pipeline_modern_spatial_resolution_test"
    ),
    after = here::here(
      "Data/targets/cz_modern/eu_r005_l014",
      "pipeline_modern_spatial_resolution_test"
    )
  )

vec_resolutions <-
  base::c("genus", "family", "functional_type", "ft_modern")

vec_size_targets <-
  base::c(
    n_genera_classified = "data_community_classified",
    n_genera_by_resolution = "data_community_by_resolution_genus",
    n_taxa_model = "data_community_model_matrix_genus"
  )

# Known genus counts of the continental model matrices after the change:
#   the evidence for the plot relative-abundance threshold, at the chosen
#   value 0.0025
data_continental_taxa_after <-
  readr::read_csv(
    file = here::here(
      "Documentation/Reports/Model_evaluation",
      "plot_relative_abundance_threshold_2026-11",
      "plot_threshold_filter_effects.csv"
    ),
    show_col_types = FALSE
  ) |>
  dplyr::filter(
    .data[["resolution"]] == "genus",
    .data[["threshold"]] == 0.0025
  ) |>
  dplyr::select(
    "scale_id" = "continent",
    "n_taxa_model_after" = "n_taxa_matrix"
  )


#----------------------------------------------------------#
# 1. CZ trial store before and after -----
#----------------------------------------------------------#

data_cz_timing <-
  vec_cz_stores |>
  purrr::imap(
    .f = ~ targets::tar_meta(
      store = .x,
      fields = tidyselect::any_of(base::c("name", "type", "seconds"))
    ) |>
      dplyr::filter(.data[["type"]] %in% base::c("stem", "pattern")) |>
      dplyr::mutate(cz_store = .y)
  ) |>
  purrr::list_rbind() |>
  dplyr::mutate(
    resolution_id = stringr::str_extract(
      .data[["name"]],
      stringr::str_c(
        "(?<=_)(", stringr::str_c(vec_resolutions, collapse = "|"), ")$"
      )
    ),
    resolution_id = dplyr::coalesce(.data[["resolution_id"]], "shared"),
    component = dplyr::case_when(
      stringr::str_starts(.data[["name"]], "list_jsdm_variance_partition") ~
        "partition",
      stringr::str_starts(.data[["name"]], "mod_jsdm") ~ "final_fit",
      stringr::str_detect(.data[["name"]], "tuning|cross_validation|_cv_") ~
        "cross_validation",
      .default = "other"
    )
  ) |>
  dplyr::summarise(
    minutes = base::round(
      base::sum(.data[["seconds"]], na.rm = TRUE) / 60,
      digits = 2
    ),
    .by = base::c("cz_store", "resolution_id", "component")
  ) |>
  dplyr::arrange(
    .data[["cz_store"]], .data[["resolution_id"]], .data[["component"]]
  )

readr::write_csv(
  data_cz_timing,
  base::file.path(path_report, "cz_modern_timing_by_component.csv")
)

data_cz_sizes <-
  vec_cz_stores |>
  purrr::imap(
    .f = ~ tibble::tibble(
      cz_store = .y,
      n_genera_classified = targets::tar_read_raw(
        vec_size_targets[["n_genera_classified"]],
        store = .x
      ) |>
        dplyr::pull("taxon") |>
        dplyr::n_distinct(),
      n_genera_by_resolution = targets::tar_read_raw(
        vec_size_targets[["n_genera_by_resolution"]],
        store = .x
      ) |>
        dplyr::pull("taxon") |>
        dplyr::n_distinct(),
      n_samples_model = targets::tar_read_raw(
        vec_size_targets[["n_taxa_model"]],
        store = .x
      ) |>
        base::nrow(),
      n_taxa_model = targets::tar_read_raw(
        vec_size_targets[["n_taxa_model"]],
        store = .x
      ) |>
        base::ncol()
    )
  ) |>
  purrr::list_rbind()

readr::write_csv(
  data_cz_sizes,
  base::file.path(path_report, "cz_modern_genus_sizes.csv")
)

# Growth of the genus model matrix in CZ, and the ratio of that growth to
#   the growth of genera before the model filters ("shrink"): the filters
#   remove a larger share of the genera once more of them are kept
value_cz_ratio_model <-
  data_cz_sizes |>
  dplyr::summarise(
    ratio = .data[["n_taxa_model"]][.data[["cz_store"]] == "after"] /
      .data[["n_taxa_model"]][.data[["cz_store"]] == "before"]
  ) |>
  dplyr::pull("ratio")

value_cz_ratio_pre_filter <-
  data_cz_sizes |>
  dplyr::summarise(
    ratio = .data[["n_genera_classified"]][
      .data[["cz_store"]] == "after"
    ] /
      .data[["n_genera_by_resolution"]][.data[["cz_store"]] == "before"]
  ) |>
  dplyr::pull("ratio")

value_cz_shrink <-
  value_cz_ratio_model / value_cz_ratio_pre_filter

# Runtime exponents per component: CZ runtime ratio = size ratio ^ exponent
data_cz_exponents <-
  data_cz_timing |>
  dplyr::filter(.data[["resolution_id"]] == "genus") |>
  tidyr::pivot_wider(
    names_from = "cz_store",
    values_from = "minutes"
  ) |>
  dplyr::mutate(
    exponent = base::log(.data[["after"]] / .data[["before"]]) /
      base::log(value_cz_ratio_model)
  ) |>
  dplyr::select("component", "exponent")


#----------------------------------------------------------#
# 2. Published modern genus units -----
#----------------------------------------------------------#

data_units <-
  readr::read_csv(
    file = path_refit_cost,
    show_col_types = FALSE
  ) |>
  dplyr::filter(
    .data[["data_source"]] == "modern",
    .data[["resolution_id"]] == "genus"
  ) |>
  dplyr::mutate(
    store = here::here(
      "Data/targets",
      stringr::str_c("modern_spatial_", .data[["scale"]]),
      .data[["scale_id"]],
      "pipeline_modern_spatial_resolution"
    )
  )

data_unit_sizes <-
  data_units |>
  dplyr::mutate(
    n_genera_classified = purrr::map_int(
      .x = .data[["store"]],
      .f = ~ targets::tar_read_raw(
        vec_size_targets[["n_genera_classified"]],
        store = .x
      ) |>
        dplyr::pull("taxon") |>
        dplyr::n_distinct()
    ),
    n_genera_by_resolution = purrr::map_int(
      .x = .data[["store"]],
      .f = ~ targets::tar_read_raw(
        vec_size_targets[["n_genera_by_resolution"]],
        store = .x
      ) |>
        dplyr::pull("taxon") |>
        dplyr::n_distinct()
    ),
    n_samples_model = purrr::map_int(
      .x = .data[["store"]],
      .f = ~ targets::tar_read_raw(
        vec_size_targets[["n_taxa_model"]],
        store = .x
      ) |>
        base::nrow()
    ),
    n_taxa_model = purrr::map_int(
      .x = .data[["store"]],
      .f = ~ targets::tar_read_raw(
        vec_size_targets[["n_taxa_model"]],
        store = .x
      ) |>
        base::ncol()
    )
  ) |>
  dplyr::select(-"store")


#----------------------------------------------------------#
# 3. Scaling scenarios -----
#----------------------------------------------------------#

# Expected matrix growth: genera before the filters grow by
#   classified / by_resolution (October); the model matrix grows by that
#   ratio times the CZ shrink. The continental units use their known
#   matrix sizes after the change instead.
data_unit_ratio <-
  data_unit_sizes |>
  dplyr::left_join(
    data_continental_taxa_after,
    by = dplyr::join_by("scale_id")
  ) |>
  dplyr::mutate(
    ratio_pre_filter = .data[["n_genera_classified"]] /
      .data[["n_genera_by_resolution"]],
    ratio_model = dplyr::if_else(
      .data[["scale"]] == "continental",
      .data[["n_taxa_model_after"]] / .data[["n_taxa_model"]],
      .data[["ratio_pre_filter"]] * value_cz_shrink
    )
  )

data_scenarios <-
  dplyr::bind_rows(
    tibble::tibble(
      scenario = "linear",
      component = base::c(
        "cross_validation", "final_fit", "partition", "other"
      ),
      exponent = 1
    ),
    data_cz_exponents |>
      dplyr::mutate(scenario = "cz_observed"),
    tibble::tibble(
      scenario = "quadratic_fit_partition",
      component = base::c(
        "cross_validation", "final_fit", "partition", "other"
      ),
      exponent = base::c(1, 2, 2, 1)
    )
  ) |>
  tidyr::pivot_wider(
    names_from = "component",
    names_prefix = "exponent_",
    values_from = "exponent"
  )

data_unit_estimate <-
  data_unit_ratio |>
  tidyr::crossing(data_scenarios) |>
  dplyr::mutate(
    hours_cv_scaled = .data[["hours_cross_validation"]] *
      .data[["ratio_model"]]^.data[["exponent_cross_validation"]],
    hours_fit_scaled = .data[["hours_final_fit"]] *
      .data[["ratio_model"]]^.data[["exponent_final_fit"]],
    hours_partition_scaled = .data[["hours_partition"]] *
      .data[["ratio_model"]]^.data[["exponent_partition"]],
    hours_other_scaled = .data[["hours_other"]] *
      .data[["ratio_model"]]^.data[["exponent_other"]],
    hours_estimate = .data[["hours_cv_scaled"]] +
      .data[["hours_fit_scaled"]] +
      .data[["hours_partition_scaled"]] +
      .data[["hours_other_scaled"]]
  ) |>
  dplyr::select(
    -tidyselect::ends_with("_scaled")
  ) |>
  dplyr::select(
    -tidyselect::starts_with("exponent_")
  ) |>
  tidyr::pivot_wider(
    names_from = "scenario",
    names_prefix = "hours_",
    values_from = "hours_estimate"
  )

readr::write_csv(
  data_unit_estimate,
  base::file.path(path_report, "modern_genus_refit_estimate_by_unit.csv")
)

data_summary_by_scale <-
  data_unit_estimate |>
  dplyr::summarise(
    n_units = dplyr::n(),
    hours_october = base::sum(.data[["hours_refit_chain"]]),
    hours_linear = base::sum(.data[["hours_linear"]]),
    hours_cz_observed = base::sum(.data[["hours_cz_observed"]]),
    hours_quadratic_fit_partition = base::sum(
      .data[["hours_quadratic_fit_partition"]]
    ),
    .by = "scale"
  )

data_summary <-
  dplyr::bind_rows(
    data_summary_by_scale,
    data_summary_by_scale |>
      dplyr::summarise(
        scale = "total",
        dplyr::across(-"scale", base::sum)
      )
  ) |>
  dplyr::mutate(
    dplyr::across(
      tidyselect::starts_with("hours_"),
      ~ base::round(.x, digits = 1)
    )
  )

readr::write_csv(
  data_summary,
  base::file.path(path_report, "modern_genus_refit_estimate_summary.csv")
)

base::print(data_cz_sizes)
base::print(data_cz_exponents)
cli::cli_inform("CZ shrink: {round(value_cz_shrink, 2)}")
base::print(data_summary)
