#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#        Refits on invented data without any change
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Fits sjSDM to invented communities whose associations are the same in
#   every slice, at the real sites, with the real climate and the real
#   number of presences of every taxon, and measures how much change the
#   analysis of the speed of change finds in them. The production stores
#   are only read; every refit is stored here.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

base::suppressWarnings(
  library(
    "here",
    quietly = TRUE,
    warn.conflicts = FALSE,
    verbose = FALSE
  )
)

base::suppressMessages(
  base::suppressWarnings(
    base::source(
      here::here("R/___setup_project___.R")
    )
  )
)

vec_function_files <-
  base::list.files(
    path = here::here("R/Functions/"),
    pattern = "*.R",
    recursive = TRUE,
    full.names = TRUE
  ) |>
  purrr::discard(
    ~ stringr::str_detect(.x, "_outdated|_legacy")
  )

targets::tar_source(files = vec_function_files)

# A failed refit is recorded and the other refits go on; the runner
#   reports the failed targets after the run.
targets::tar_option_set(
  seed = load_active_config_value("seed"),
  format = "qs",
  error = "continue"
)


#----------------------------------------------------------#
# 1. Targets -----
#----------------------------------------------------------#

base::list(
  # The settings of the active profile; read on every run so that a
  #   configuration change reaches the targets below.
  targets::tar_target(
    name = "config_association_change_checks",
    command = load_active_config_value("association_change_checks"),
    cue = targets::tar_cue(mode = "always")
  ),
  # The parts of the configuration, so that a change of one part does not
  #   invalidate the targets that use the others.
  targets::tar_target(
    name = "config_association_change_checks_design",
    command = purrr::chuck(config_association_change_checks, "design")
  ),
  targets::tar_target(
    name = "config_association_invented_data",
    command = purrr::chuck(
      config_association_change_checks,
      "invented_data"
    )
  ),
  targets::tar_target(
    name = "config_association_unchanged_check",
    command = purrr::chuck(
      config_association_change_checks,
      "unchanged_check"
    )
  ),
  targets::tar_target(
    name = "config_association_change_measures",
    command = purrr::chuck(config_association_change_checks, "measures")
  ),
  # The pinned file of production association records.
  targets::tar_target(
    name = "file_association_change_checks_source_records",
    command = here::here(
      purrr::chuck(config_association_change_checks, "source_records_file")
    ),
    format = "file"
  ),
  # The pinned production records read into memory, so that the design
  #   reruns when the pinned file changes.
  targets::tar_target(
    name = "data_association_change_checks_source_records",
    command = qs2::qs_read(
      file = file_association_change_checks_source_records
    )
  ),
  # The group and the region of every site, as in the main analysis.
  targets::tar_target(
    name = "data_association_change_checks_site_groups",
    command = build_association_site_group_table(
      data_source_records = data_association_change_checks_source_records,
      list_config = config_association_change_checks_design
    )
  ),
  # One row per slice, division and group, as in the main analysis.
  targets::tar_target(
    name = "data_association_change_checks_design",
    command = build_association_site_group_design(
      data_source_records = data_association_change_checks_source_records,
      list_config = config_association_change_checks_design
    )
  ),
  # One row per refit: every invented data set uses one division.
  targets::tar_target(
    name = "data_association_unchanged_design",
    command = build_association_unchanged_check_design(
      data_design = data_association_change_checks_design,
      n_data_sets = purrr::chuck(
        config_association_unchanged_check,
        "n_data_sets"
      ),
      vec_seed_offsets = purrr::chuck(
        config_association_unchanged_check,
        "seed_offsets"
      )
    )
  ),
  # Communities, climate and sites of the production models.
  targets::tar_target(
    name = "data_association_slice_inputs",
    command = load_association_slice_inputs(
      data_models = dplyr::distinct(
        data_association_change_checks_design,
        .data[["continent_id"]],
        .data[["age"]],
        .data[["store_path"]],
        .data[["target_suffix"]]
      )
    )
  ),
  # One row per continent and invented data set.
  targets::tar_target(
    name = "data_association_unchanged_data_sets",
    command = dplyr::distinct(
      data_association_unchanged_design,
      .data[["continent_id"]],
      .data[["data_set"]],
      .data[["seed_data_set"]]
    )
  ),
  # The invented communities of one data set, one row per slice.
  targets::tar_target(
    name = "data_association_unchanged_communities",
    command = dplyr::mutate(
      build_association_unchanged_communities(
        data_slice_inputs = dplyr::semi_join(
          data_association_slice_inputs,
          data_association_unchanged_data_sets,
          by = dplyr::join_by("continent_id")
        ),
        data_coords = dplyr::distinct(
          dplyr::semi_join(
            data_association_change_checks_site_groups,
            data_association_unchanged_data_sets,
            by = dplyr::join_by("continent_id")
          ),
          .data[["dataset_name"]],
          .data[["coord_long"]],
          .data[["coord_lat"]]
        ),
        seed = dplyr::pull(
          data_association_unchanged_data_sets,
          "seed_data_set"
        ),
        loading_strength = purrr::chuck(
          config_association_invented_data,
          "loading_strength"
        ),
        climate_effect = purrr::chuck(
          config_association_unchanged_check,
          "climate_effect"
        ),
        n_factors = purrr::chuck(
          config_association_invented_data,
          "n_factors"
        ),
        persistence = purrr::chuck(
          config_association_invented_data,
          "persistence"
        ),
        spatial_share = purrr::chuck(
          config_association_unchanged_check,
          "spatial_share"
        ),
        spatial_range = purrr::chuck(
          config_association_invented_data,
          "spatial_range"
        )
      ),
      data_set = dplyr::pull(
        data_association_unchanged_data_sets,
        "data_set"
      )
    ),
    pattern = map(data_association_unchanged_data_sets)
  ),
  # One branch per refit, so that a failed fit does not stop the others
  #   and a run can resume. The fits run one after another on the GPU.
  targets::tar_target(
    name = "data_association_unchanged_fit",
    command = fit_association_site_group_model(
      data_design_row = data_association_unchanged_design,
      data_site_groups = data_association_change_checks_site_groups,
      max_linear_trend_slope = purrr::chuck(
        config_association_unchanged_check,
        "convergence",
        "max_linear_trend_slope"
      ),
      max_median_diff = purrr::chuck(
        config_association_unchanged_check,
        "convergence",
        "max_median_diff"
      ),
      mat_community = purrr::chuck(
        dplyr::semi_join(
          data_association_unchanged_communities,
          data_association_unchanged_design,
          by = dplyr::join_by("continent_id", "data_set", "age")
        ),
        "mat_community",
        1L
      )
    ),
    pattern = map(data_association_unchanged_design)
  ),
  # The false change per invented data set, its mean and the frozen rule.
  targets::tar_target(
    name = "list_association_unchanged_summary",
    command = summarise_association_unchanged_check(
      data_records = data_association_unchanged_fit,
      lag_retained = purrr::chuck(
        config_association_change_measures,
        "lag_retained"
      ),
      min_lag = purrr::chuck(config_association_change_measures, "min_lag"),
      age_boundary = purrr::chuck(
        config_association_change_measures,
        "age_boundary"
      ),
      max_false_speed = purrr::chuck(
        config_association_unchanged_check,
        "max_false_speed"
      ),
      min_false_retained = purrr::chuck(
        config_association_unchanged_check,
        "min_false_retained"
      ),
      min_n_minority = purrr::chuck(
        config_association_change_checks,
        "min_n_minority"
      )
    )
  )
)
