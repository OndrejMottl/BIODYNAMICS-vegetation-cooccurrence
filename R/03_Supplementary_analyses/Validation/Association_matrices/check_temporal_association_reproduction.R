#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#     Check the association records against the June fits
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Reproduction check of the association-record functions. A preliminary,
#   uncommitted exploration compared the residual correlation matrices of
#   the June 2026 temporal fits between slices (Spearman correlation of the
#   off-diagonal elements on the shared taxa) and reported, for example,
#   Europe 500 vs 1000 cal yr BP: 0.386 on 56 shared taxa, and 500 vs
#   1500 cal yr BP: 0.413 on 54 shared taxa, with 595 slice pairs in
#   Europe (35 slices) and 741 in North America (39 slices). This script
#   rebuilds the records of the archived June stores with the committed
#   functions and recomputes those values, so that a difference shows up
#   and can be explained.
# Inputs: the archived June temporal stores (read-only), in
#   Data/targets/_archive/2026-11-23_june_temporal_fits/. The metadata
#   checksum of each store is compared before and after; any change is
#   fatal.
# Output (Documentation/Reports/Model_evaluation/
#   association_matrices_2026-12/):
#   - june_temporal_slice_pair_similarity.csv: every slice pair per
#     continent with the shared and union taxon counts and the Spearman
#     similarity on the shared taxa;
#   - june_temporal_reproduction_check.csv: the reported values next to
#     the recomputed ones.
# The similarity statistic is computed inline here; the tested
#   association-similarity functions replace it later.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

base::source(
  here::here("R/___setup_project___.R")
)

path_archive <-
  here::here("Data/targets/_archive/2026-11-23_june_temporal_fits")

path_output <-
  here::here(
    "Documentation/Reports/Model_evaluation/association_matrices_2026-12"
  )

base::dir.create(
  path = path_output,
  showWarnings = FALSE,
  recursive = TRUE
)

# The reported similarities were rounded to three decimals, so a
#   recomputed value matches when it is within half a unit of the third
#   decimal.
tolerance_rounding <- 0.0005

data_june_stores <-
  tibble::tibble(
    continent_id = base::c("europe", "america")
  ) |>
  dplyr::mutate(
    store_path = base::file.path(
      path_archive,
      stringr::str_c("paleo_temporal_", .data[["continent_id"]]),
      "pipeline_paleo_temporal"
    ),
    store_exists = fs::dir_exists(.data[["store_path"]])
  )

if (
  !base::all(dplyr::pull(data_june_stores, "store_exists"))
) {
  cli::cli_abort("The archived June temporal stores are missing.")
}

vec_store_paths <-
  dplyr::pull(data_june_stores, "store_path")

data_checksums_before <-
  compute_store_metadata_checksums(vec_store_paths = vec_store_paths)


#----------------------------------------------------------#
# 1. Build and load the June records -----
#----------------------------------------------------------#

list_store_meta <-
  vec_store_paths |>
  rlang::set_names() |>
  purrr::map(
    .f = ~ targets::tar_meta(
      fields = base::c("name", "error", "data", "time"),
      complete_only = FALSE,
      store = .x
    )
  )

# Every slice with a model record in the store; failed slices keep an
#   explicit status in the records.
data_temporal_slice_index <-
  data_june_stores |>
  purrr::pmap(
    .f = ~ purrr::chuck(list_store_meta, ..2) |>
      dplyr::filter(
        stringr::str_detect(
          .data[["name"]],
          "^model_jsdm_selected_timeslice_[0-9]+$"
        )
      ) |>
      dplyr::mutate(
        continent_id = ..1,
        store_path = ..2,
        store_exists = ..3,
        age = stringr::str_extract(.data[["name"]], "[0-9]+$") |>
          base::as.numeric(),
        model_source = "main",
        coverage_category = NA_character_
      ) |>
      dplyr::select(
        "continent_id",
        "store_path",
        "store_exists",
        "age",
        "model_source",
        "coverage_category"
      )
  ) |>
  purrr::list_rbind()

data_record_index <-
  build_association_record_index(
    data_spatial_store_index = tibble::tibble(
      data_source = base::character(),
      scale = base::character(),
      scale_id = base::character(),
      store_path = base::character(),
      store_exists = base::logical()
    ),
    data_temporal_slice_index = data_temporal_slice_index,
    data_spatial_grid = readr::read_csv(
      file = here::here("Data/Input/spatial_grid.csv"),
      show_col_types = FALSE
    ),
    data_resolution_plan = tibble::tibble(
      data_source = "paleo",
      resolution_id = "genus",
      record_status_planned = "read"
    ),
    temporal_target_naming = "june_archive"
  )

data_june_records <-
  data_record_index |>
  dplyr::select(
    "record_id",
    "store_path",
    "model_target_name",
    "input_target_name",
    "sample_ids_target_name",
    "regularization_target_name",
    "related_target_suffix"
  ) |>
  purrr::pmap(
    .f = ~ load_model_association_record(
      store_path = ..2,
      data_meta = purrr::chuck(list_store_meta, ..2),
      model_target_name = ..3,
      input_target_name = ..4,
      sample_ids_target_name = ..5,
      regularization_target_name = ..6,
      related_target_suffix = ..7
    ) |>
      dplyr::mutate(record_id = ..1, .before = 1L)
  ) |>
  purrr::list_rbind()

data_june_records_indexed <-
  data_record_index |>
  dplyr::left_join(
    data_june_records,
    by = dplyr::join_by(record_id),
    relationship = "one-to-one",
    unmatched = "error"
  )

validate_association_matrix_records(
  data_records = data_june_records_indexed
)

data_june_status <-
  data_june_records_indexed |>
  dplyr::count(.data[["continent_id"]], .data[["record_status"]])


#----------------------------------------------------------#
# 2. Compare all slice pairs -----
#----------------------------------------------------------#

data_june_fitted <-
  data_june_records_indexed |>
  dplyr::filter(.data[["record_status"]] == "fitted") |>
  dplyr::select("continent_id", "age", "mat_residual_correlation")

data_slice_pairs <-
  data_june_fitted |>
  dplyr::inner_join(
    data_june_fitted,
    by = dplyr::join_by(continent_id, age < age),
    suffix = base::c("_1", "_2"),
    relationship = "many-to-many"
  )

data_pair_similarity <-
  data_slice_pairs |>
  dplyr::mutate(
    n_shared_taxa = purrr::map2_int(
      .x = .data[["mat_residual_correlation_1"]],
      .y = .data[["mat_residual_correlation_2"]],
      .f = ~ base::length(
        base::intersect(base::rownames(.x), base::rownames(.y))
      )
    ),
    n_union_taxa = purrr::map2_int(
      .x = .data[["mat_residual_correlation_1"]],
      .y = .data[["mat_residual_correlation_2"]],
      .f = ~ base::length(
        base::union(base::rownames(.x), base::rownames(.y))
      )
    ),
    similarity_spearman_shared = purrr::map2_dbl(
      .x = .data[["mat_residual_correlation_1"]],
      .y = .data[["mat_residual_correlation_2"]],
      .f = ~ {
        vec_shared_taxa <-
          base::intersect(base::rownames(.x), base::rownames(.y))
        if (
          base::length(vec_shared_taxa) < 3L
        ) {
          return(NA_real_)
        }
        mat_shared_1 <-
          .x[vec_shared_taxa, vec_shared_taxa]
        mat_shared_2 <-
          .y[vec_shared_taxa, vec_shared_taxa]
        stats::cor(
          x = mat_shared_1[base::upper.tri(mat_shared_1)],
          y = mat_shared_2[base::upper.tri(mat_shared_2)],
          method = "spearman"
        )
      }
    ),
    lag_years = .data[["age_2"]] - .data[["age_1"]]
  ) |>
  dplyr::select(
    "continent_id",
    "age_1",
    "age_2",
    "lag_years",
    "n_shared_taxa",
    "n_union_taxa",
    "similarity_spearman_shared"
  ) |>
  dplyr::arrange(.data[["continent_id"]], .data[["age_1"]], .data[["age_2"]])


#----------------------------------------------------------#
# 3. Compare with the reported values -----
#----------------------------------------------------------#

data_reported_values <-
  tibble::tribble(
    ~check_id, ~continent_id, ~age_1, ~age_2, ~reported_value,
    "pair_similarity", "europe", 500, 1000, 0.386,
    "pair_shared_taxa", "europe", 500, 1000, 56,
    "pair_similarity", "europe", 500, 1500, 0.413,
    "pair_shared_taxa", "europe", 500, 1500, 54,
    "n_slice_pairs", "europe", NA, NA, 595,
    "n_slices", "europe", NA, NA, 35,
    "n_slice_pairs", "america", NA, NA, 741,
    "n_slices", "america", NA, NA, 39
  )

data_recomputed_pairs <-
  data_pair_similarity |>
  dplyr::select(
    "continent_id",
    "age_1",
    "age_2",
    pair_similarity = "similarity_spearman_shared",
    pair_shared_taxa = "n_shared_taxa"
  ) |>
  tidyr::pivot_longer(
    cols = base::c("pair_similarity", "pair_shared_taxa"),
    names_to = "check_id",
    values_to = "recomputed_value"
  )

data_recomputed_counts <-
  data_june_fitted |>
  dplyr::count(.data[["continent_id"]], name = "n_slices") |>
  dplyr::mutate(
    n_slice_pairs = .data[["n_slices"]] * (.data[["n_slices"]] - 1L) / 2
  ) |>
  tidyr::pivot_longer(
    cols = base::c("n_slices", "n_slice_pairs"),
    names_to = "check_id",
    values_to = "recomputed_value"
  )

data_reproduction_check <-
  dplyr::bind_rows(
    data_reported_values |>
      dplyr::filter(!base::is.na(.data[["age_1"]])) |>
      dplyr::left_join(
        data_recomputed_pairs,
        by = dplyr::join_by(check_id, continent_id, age_1, age_2),
        relationship = "one-to-one"
      ),
    data_reported_values |>
      dplyr::filter(base::is.na(.data[["age_1"]])) |>
      dplyr::left_join(
        data_recomputed_counts,
        by = dplyr::join_by(check_id, continent_id),
        relationship = "one-to-one"
      )
  ) |>
  dplyr::mutate(
    difference = .data[["recomputed_value"]] - .data[["reported_value"]],
    flag_matches_rounding = dplyr::if_else(
      condition = .data[["check_id"]] == "pair_similarity",
      true = base::abs(.data[["difference"]]) <=
        .env[["tolerance_rounding"]],
      false = .data[["difference"]] == 0
    )
  )


#----------------------------------------------------------#
# 4. Confirm the stores were not changed and save -----
#----------------------------------------------------------#

data_checksums_after <-
  compute_store_metadata_checksums(vec_store_paths = vec_store_paths)

if (
  !base::identical(data_checksums_before, data_checksums_after)
) {
  cli::cli_abort("Target metadata of the June stores changed during the run.")
}

readr::write_csv(
  x = data_pair_similarity,
  file = base::file.path(path_output, "june_temporal_slice_pair_similarity.csv")
)

readr::write_csv(
  x = data_reproduction_check,
  file = base::file.path(path_output, "june_temporal_reproduction_check.csv")
)

base::print(data_june_status)
base::print(data_reproduction_check, width = Inf)
