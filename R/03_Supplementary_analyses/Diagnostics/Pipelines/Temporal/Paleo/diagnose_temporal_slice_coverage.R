#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#      Diagnose the data coverage of fossil temporal slices
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Diagnostic behind the temporal coverage categories (decided on
#   13 Dec 2026). For every temporal slice of the Europe, America, and
#   Asia stores it reports the number of sites, the number of taxa, the
#   number of informative taxa under the main taxon rule and under the
#   relaxed low-coverage rule, the CV feasibility status, and whether the
#   main-route model was fitted.
# A taxon is informative when it is present in at least min_n_samples
#   samples (main rule) or low_coverage_min_taxon_samples samples
#   (relaxed rule), in at least min_n_cores samples, and not in every
#   sample. Presences are counted per sample; the count equals the count
#   per site only when each slice has one sample per site, which the
#   script checks and reports in `flag_one_sample_per_site`.
# Inputs: the paleo temporal stores (read-only) and the profiles
#   project_paleo_temporal_<continent>. Pass "--store-root=<path>" to
#   read stores from another checkout (for example the main checkout
#   when run from a worktree); the default is Data/targets.
# Output (Documentation/Reports/Model_evaluation/
#   temporal_slice_coverage_2026-12/):
#   - temporal_slice_coverage_diagnostics.csv


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

suppressMessages(
  suppressWarnings(
    source(
      here::here("R/___setup_project___.R")
    )
  )
)

vec_continents <-
  base::c("europe", "america", "asia")

vec_store_root_argument <-
  base::commandArgs(trailingOnly = TRUE) |>
  stringr::str_subset(pattern = "^--store-root=")

path_store_root <-
  if (
    base::length(vec_store_root_argument) == 1L
  ) {
    stringr::str_remove(
      string = vec_store_root_argument,
      pattern = "^--store-root="
    )
  } else {
    here::here("Data/targets")
  }

dir_output <-
  here::here(
    "Documentation/Reports/Model_evaluation",
    "temporal_slice_coverage_2026-12"
  )

fs::dir_create(dir_output)


#----------------------------------------------------------#
# 1. Read the slice descriptors per continent -----
#----------------------------------------------------------#

data_slice_coverage_diagnostics <-
  vec_continents |>
  purrr::map(
    .f = ~ {
      sel_continent_id <- .x

      config_name <-
        stringr::str_c("project_paleo_temporal_", sel_continent_id)

      path_store_relative <-
        resolve_pipeline_store_path(
          pipeline_script = "R/Pipelines/pipeline_paleo_temporal.R",
          target_store = load_config_value(
            config_id = config_name,
            value = "target_store"
          )
        ) |>
        fs::path_rel(start = here::here("Data/targets"))

      store_path <-
        fs::path(path_store_root, path_store_relative)

      assertthat::assert_that(
        fs::dir_exists(store_path),
        msg = stringr::str_c("Temporal store not found: ", store_path)
      )

      list_data_processing <-
        load_config_value(
          config_id = config_name,
          value = "data_processing"
        )

      n_min_samples <-
        purrr::chuck(list_data_processing, "min_n_samples")

      n_min_cores <-
        purrr::chuck(list_data_processing, "min_n_cores")

      n_min_samples_low_coverage <-
        load_config_value(
          config_id = config_name,
          value = base::c(
            "temporal_slices",
            "coverage",
            "low_coverage_min_taxon_samples"
          )
        )

      data_meta <-
        targets::tar_meta(
          store = store_path,
          fields = base::c("name", "bytes", "error")
        )

      vec_slice_ids <-
        data_meta |>
        dplyr::filter(
          stringr::str_detect(
            string = .data[["name"]],
            pattern = "^data_cross_validation_feasibility_timeslice_[0-9]+$"
          )
        ) |>
        dplyr::pull("name") |>
        stringr::str_remove(
          pattern = "^data_cross_validation_feasibility_"
        )

      vec_slice_ids |>
        purrr::map(
          .f = ~ {
            data_feasibility <-
              base::tryCatch(
                expr = targets::tar_read_raw(
                  name = stringr::str_c(
                    "data_cross_validation_feasibility_", .x
                  ),
                  store = store_path
                ),
                error = function(condition) NULL
              )

            if (
              !base::is.data.frame(data_feasibility)
            ) {
              return(NULL)
            }

            data_community <-
              base::tryCatch(
                expr = targets::tar_read_raw(
                  name = stringr::str_c("data_community_prepared_", .x),
                  store = store_path
                ),
                error = function(condition) NULL
              )

            vec_presences <-
              if (
                base::is.null(data_community)
              ) {
                NULL
              } else {
                base::colSums(base::as.matrix(data_community) == 1)
              }

            n_rows_community <-
              if (
                base::is.null(data_community)
              ) {
                NA_integer_
              } else {
                base::nrow(data_community)
              }

            data_model_meta <-
              data_meta |>
              dplyr::filter(
                .data[["name"]] == stringr::str_c("mod_jsdm_", .x)
              )

            # A built NULL model (no fit) is stored in a few bytes.
            tibble::tibble(
              slice_id = .x,
              age = stringr::str_extract(
                string = .x,
                pattern = "[0-9]+$"
              ) |>
                base::as.numeric(),
              n_sites = purrr::chuck(data_feasibility, "n_locations"),
              n_samples = n_rows_community,
              n_taxa = base::length(vec_presences),
              n_informative_taxa_main = base::sum(
                vec_presences >= n_min_samples &
                  vec_presences >= n_min_cores &
                  vec_presences < n_rows_community
              ),
              n_informative_taxa_low_coverage = base::sum(
                vec_presences >= n_min_samples_low_coverage &
                  vec_presences >= n_min_cores &
                  vec_presences < n_rows_community
              ),
              cv_feasibility_status = purrr::chuck(
                data_feasibility,
                "cv_feasibility_status"
              ),
              effective_folds = purrr::chuck(
                data_feasibility,
                "effective_folds"
              ),
              flag_main_model_fitted = base::nrow(data_model_meta) == 1L &&
                base::is.na(data_model_meta[["error"]]) &&
                base::isTRUE(data_model_meta[["bytes"]] > 1000)
            )
          }
        ) |>
        purrr::list_rbind() |>
        dplyr::mutate(continent_id = sel_continent_id)
    }
  ) |>
  purrr::list_rbind() |>
  dplyr::mutate(
    flag_one_sample_per_site = .data[["n_samples"]] == .data[["n_sites"]]
  ) |>
  dplyr::relocate("continent_id") |>
  dplyr::arrange(.data[["continent_id"]], .data[["age"]])


#----------------------------------------------------------#
# 2. Write and summarise -----
#----------------------------------------------------------#

readr::write_csv(
  x = data_slice_coverage_diagnostics,
  file = base::file.path(
    dir_output,
    "temporal_slice_coverage_diagnostics.csv"
  )
)

data_slice_coverage_diagnostics |>
  dplyr::count(
    .data[["continent_id"]],
    .data[["cv_feasibility_status"]],
    .data[["flag_main_model_fitted"]]
  ) |>
  base::print(n = Inf)

data_slice_coverage_diagnostics |>
  dplyr::filter(!.data[["flag_main_model_fitted"]]) |>
  base::print(n = Inf, width = Inf)

base::message(
  "Slices with more samples than sites: ",
  base::sum(
    !data_slice_coverage_diagnostics[["flag_one_sample_per_site"]],
    na.rm = TRUE
  )
)
