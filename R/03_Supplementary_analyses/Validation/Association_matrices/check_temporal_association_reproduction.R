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
# Reproduction check of the association records and the association-
#   similarity engine. A preliminary, uncommitted exploration compared the
#   residual correlation matrices of the June 2026 temporal fits between
#   slices (Spearman correlation of the off-diagonal elements on the shared
#   taxa, the 'shared' mode here), fitted an exponential-plus-floor decay
#   with lag, compared it with a label-permutation null, and regressed the
#   similarity on lag, site count and shared taxa. Its pair values are
#   kept in Documentation/Manuscript/planning_2026-10/data/
#   lag_similarity.csv and its summary table in the description of the
#   similarity work package. This script rebuilds the records of the
#   archived June stores with the committed functions, recomputes every
#   pair and the summary in the three similarity modes, and sets the
#   recomputed values next to the reported ones, so that a difference shows
#   up and can be explained.
# Inputs: the archived June temporal stores (read-only), in
#   Data/targets/_archive/2026-11-23_june_temporal_fits/. The metadata
#   checksum of each store is compared before and after; any change is
#   fatal. The preliminary pair values (lag_similarity.csv).
# Output (Documentation/Reports/Model_evaluation/
#   association_matrices_2026-12/):
#   - june_temporal_slice_pair_similarity.csv: every slice pair per
#     continent and similarity mode, with the shared and union taxon
#     counts, the similarity, its permutation null and the exceedance;
#   - june_temporal_pair_comparison.csv: per continent, the recomputed
#     'shared' pair values against the preliminary ones;
#   - june_temporal_decay_summary.csv: the decay, null and exceedance
#     summary per continent and mode;
#   - june_temporal_covariate_models.csv: the covariate regression per
#     continent, mode and pair scope (all pairs, or lags of 2 kyr or more);
#   - june_temporal_reproduction_check.csv: the reported values next to the
#     recomputed ones.
# The settings are those of the Stage 04 association-decay component, so
#   that June and the current fits are summarised alike.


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

file_preliminary_pairs <-
  here::here(
    "Documentation/Manuscript/planning_2026-10/data/lag_similarity.csv"
  )

base::dir.create(
  path = path_output,
  showWarnings = FALSE,
  recursive = TRUE
)

# Settings of the association-decay analysis (as in the Stage 04 component
#   06_analyse_paleo_temporal_association_decay.R). The rarefied subset
#   size is the smallest shared-taxon count among the compared pairs.
list_settings <-
  base::list(
    vec_methods = base::c("union_zero", "shared", "rarefied"),
    min_shared_taxa = 10L,
    n_permutations = 999L,
    n_rarefied_subsets = 100L,
    n_bootstrap = 999L,
    seed = 1234L,
    min_separation = 2000,
    vec_long_separation_range = base::c(13500, 20000)
  )

n_workers <-
  base::min(24L, parallelly::availableCores(omit = 2L))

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

data_june_fitted <-
  data_june_records_indexed |>
  dplyr::filter(.data[["record_status"]] == "fitted")


#----------------------------------------------------------#
# 2. Compute the similarity of every slice pair -----
#----------------------------------------------------------#

data_june_pairs <-
  build_association_pair_table(
    data_records = data_june_fitted,
    vec_group_columns = "continent_id",
    separation_column = "age",
    min_shared_taxa = purrr::chuck(list_settings, "min_shared_taxa")
  )

n_rarefied_taxa_june <-
  data_june_pairs |>
  dplyr::filter(.data[["flag_comparable"]]) |>
  dplyr::pull("n_shared_taxa") |>
  base::min()

future::plan(strategy = future::multisession, workers = n_workers)

data_june_similarity <-
  purrr::chuck(list_settings, "vec_methods") |>
  purrr::map(
    .f = ~ compute_association_pair_similarity(
      data_pairs = data_june_pairs,
      data_records = data_june_fitted,
      method = .x,
      min_shared_taxa = purrr::chuck(list_settings, "min_shared_taxa"),
      n_rarefied_taxa = n_rarefied_taxa_june,
      n_rarefied_subsets = purrr::chuck(list_settings, "n_rarefied_subsets"),
      n_permutations = purrr::chuck(list_settings, "n_permutations"),
      seed = purrr::chuck(list_settings, "seed")
    )
  ) |>
  purrr::list_rbind()


#----------------------------------------------------------#
# 3. Compare the pairs with the preliminary values -----
#----------------------------------------------------------#

data_preliminary_pairs <-
  readr::read_csv(
    file = file_preliminary_pairs,
    show_col_types = FALSE
  ) |>
  dplyr::select(
    continent_id = "continent",
    age_1 = "a1",
    age_2 = "a2",
    similarity_preliminary = "obs",
    null_mean_preliminary = "null",
    null_upr_95_preliminary = "null_hi",
    n_shared_taxa_preliminary = "n_shared"
  )

data_pairs_joined <-
  data_june_similarity |>
  dplyr::filter(.data[["method"]] == "shared") |>
  dplyr::full_join(
    data_preliminary_pairs,
    by = dplyr::join_by(continent_id, age_1, age_2),
    relationship = "one-to-one"
  )

data_pair_comparison <-
  data_pairs_joined |>
  dplyr::summarise(
    n_pairs_recomputed = base::sum(!base::is.na(.data[["pair_id"]])),
    n_pairs_preliminary = base::sum(
      !base::is.na(.data[["similarity_preliminary"]])
    ),
    n_pairs_matched = base::sum(
      !base::is.na(.data[["pair_id"]]) &
        !base::is.na(.data[["similarity_preliminary"]])
    ),
    n_shared_taxa_mismatched = base::sum(
      .data[["n_shared_taxa"]] != .data[["n_shared_taxa_preliminary"]],
      na.rm = TRUE
    ),
    similarity_max_abs_difference = base::max(
      base::abs(
        .data[["similarity"]] - .data[["similarity_preliminary"]]
      ),
      na.rm = TRUE
    ),
    null_mean_mean_difference = base::mean(
      .data[["null_mean"]] - .data[["null_mean_preliminary"]],
      na.rm = TRUE
    ),
    null_upr_95_mean_difference = base::mean(
      .data[["null_upr_95"]] - .data[["null_upr_95_preliminary"]],
      na.rm = TRUE
    ),
    null_upr_95_max_abs_difference = base::max(
      base::abs(
        .data[["null_upr_95"]] - .data[["null_upr_95_preliminary"]]
      ),
      na.rm = TRUE
    ),
    null_upr_95_correlation = stats::cor(
      x = .data[["null_upr_95"]],
      y = .data[["null_upr_95_preliminary"]],
      use = "complete.obs"
    ),
    n_exceeding_recomputed = base::sum(
      .data[["flag_exceeds_null"]],
      na.rm = TRUE
    ),
    n_exceeding_preliminary = base::sum(
      .data[["similarity_preliminary"]] >
        .data[["null_upr_95_preliminary"]],
      na.rm = TRUE
    ),
    .by = "continent_id"
  )


#----------------------------------------------------------#
# 4. Fit the decay and the covariate model -----
#----------------------------------------------------------#

data_june_groups <-
  data_june_similarity |>
  dplyr::filter(.data[["flag_comparable"]]) |>
  tidyr::nest(
    data_pairs = -base::c("continent_id", "method")
  )

data_june_decay <-
  data_june_groups |>
  dplyr::mutate(
    data_decay_fit = purrr::map(
      .x = .data[["data_pairs"]],
      .f = ~ fit_association_decay(
        data_pairs = .x,
        min_separation = purrr::chuck(list_settings, "min_separation")
      )
    ),
    data_decay_bootstrap = purrr::map(
      .x = .data[["data_pairs"]],
      .f = ~ compute_association_bootstrap(
        data_pairs = .x,
        fit_function = fit_association_decay,
        n_bootstrap = purrr::chuck(list_settings, "n_bootstrap"),
        seed = purrr::chuck(list_settings, "seed"),
        min_separation = purrr::chuck(list_settings, "min_separation")
      )
    ),
    data_decay_summary = purrr::pmap(
      .l = base::list(
        .data[["data_pairs"]],
        .data[["data_decay_fit"]],
        .data[["data_decay_bootstrap"]]
      ),
      .f = ~ summarise_association_decay(
        data_pairs = ..1,
        data_decay_fit = ..2,
        data_decay_bootstrap = ..3,
        min_separation = purrr::chuck(list_settings, "min_separation"),
        vec_long_separation_range = purrr::chuck(
          list_settings,
          "vec_long_separation_range"
        )
      )
    ),
    # The preliminary table does not say whether its 'permutation-null
    #   97.5th percentile' is averaged over all pairs or over the pairs of
    #   the decay fit; both are kept.
    null_upr_95_mean_all_pairs = purrr::map_dbl(
      .x = .data[["data_pairs"]],
      .f = ~ base::mean(dplyr::pull(.x, "null_upr_95"), na.rm = TRUE)
    )
  )

future::plan(strategy = future::sequential)

data_june_decay_summary <-
  data_june_decay |>
  dplyr::select(
    "continent_id",
    "method",
    "data_decay_summary",
    "null_upr_95_mean_all_pairs"
  ) |>
  tidyr::unnest("data_decay_summary")

# The preliminary table does not say which pairs entered the regression;
#   both scopes are fitted, the 'turnover_share' term only for union_zero.
data_june_covariates <-
  tidyr::expand_grid(
    data_june_groups,
    covariate_scope = base::c("all_pairs", "decay_fit_pairs")
  ) |>
  dplyr::mutate(
    data_covariates = purrr::pmap(
      .l = base::list(
        .data[["data_pairs"]],
        .data[["method"]],
        .data[["covariate_scope"]]
      ),
      .f = ~ fit_association_covariate_model(
        data_pairs = ..1,
        flag_turnover_share = ..2 == "union_zero",
        min_separation = dplyr::if_else(
          condition = ..3 == "all_pairs",
          true = 0,
          false = purrr::chuck(list_settings, "min_separation")
        )
      )
    )
  ) |>
  dplyr::select(
    "continent_id",
    "method",
    "covariate_scope",
    "data_covariates"
  ) |>
  tidyr::unnest("data_covariates")


#----------------------------------------------------------#
# 5. Compare with the reported values -----
#----------------------------------------------------------#

# The reported values and the tolerance given by their rounding; the
#   bootstrap and permutation values also differ by Monte Carlo error.
data_reported_values <-
  tibble::tribble(
    ~check_id, ~continent_id, ~reported_value, ~tolerance,
    "n_slices", "europe", 35, 0,
    "n_slices", "america", 39, 0,
    "n_slice_pairs", "europe", 595, 0,
    "n_slice_pairs", "america", 741, 0,
    "half_life_kyr", "america", 2.1, 0.05,
    "half_life_kyr", "europe", 2.2, 0.05,
    "s0", "america", 0.59, 0.005,
    "s0", "europe", 0.50, 0.005,
    "floor", "america", 0.116, 0.0005,
    "floor", "europe", 0.096, 0.0005,
    "floor_lwr_95", "america", 0.095, 0.0005,
    "floor_lwr_95", "europe", 0.067, 0.0005,
    "floor_upr_95", "america", 0.131, 0.0005,
    "floor_upr_95", "europe", 0.115, 0.0005,
    "null_upr_95_mean_all_pairs", "america", 0.095, 0.0005,
    "null_upr_95_mean_all_pairs", "europe", 0.116, 0.0005,
    "null_upr_95_mean_fit_pairs", "america", 0.095, 0.0005,
    "null_upr_95_mean_fit_pairs", "europe", 0.116, 0.0005,
    "fraction_exceeding_long", "america", 0.50, 0.005,
    "fraction_exceeding_long", "europe", 0.31, 0.005,
    "coef_log_separation", "america", -0.109, 0.0005,
    "coef_log_separation", "europe", -0.116, 0.0005,
    "coef_log_n_sites_min", "america", 0.098, 0.0005,
    "coef_log_n_sites_min", "europe", 0.073, 0.0005,
    "coef_log_n_shared_taxa", "america", -0.134, 0.0005,
    "coef_log_n_shared_taxa", "europe", -0.195, 0.0005,
    "r_squared", "america", 0.660, 0.0005,
    "r_squared", "europe", 0.685, 0.0005,
    "pair_similarity_500_1000", "europe", 0.386, 0.0005,
    "pair_shared_taxa_500_1000", "europe", 56, 0,
    "pair_similarity_500_1500", "europe", 0.413, 0.0005,
    "pair_shared_taxa_500_1500", "europe", 54, 0
  )

data_recomputed_decay <-
  data_june_decay_summary |>
  dplyr::filter(.data[["method"]] == "shared") |>
  dplyr::mutate(
    half_life_kyr = .data[["half_life"]] / 1000,
    null_upr_95_mean_fit_pairs = .data[["null_upr_95_mean"]]
  ) |>
  dplyr::select(
    "continent_id",
    "half_life_kyr",
    "s0",
    "floor",
    "floor_lwr_95",
    "floor_upr_95",
    "null_upr_95_mean_all_pairs",
    "null_upr_95_mean_fit_pairs",
    "fraction_exceeding_long"
  ) |>
  tidyr::pivot_longer(
    cols = -"continent_id",
    names_to = "check_id",
    values_to = "recomputed_value"
  )

data_recomputed_covariates <-
  data_june_covariates |>
  dplyr::filter(.data[["method"]] == "shared") |>
  dplyr::mutate(
    check_id = dplyr::case_match(
      .data[["term"]],
      "log(separation)" ~ "coef_log_separation",
      "log(n_sites_min)" ~ "coef_log_n_sites_min",
      "log(n_shared_taxa)" ~ "coef_log_n_shared_taxa",
      .default = NA_character_
    )
  ) |>
  dplyr::filter(!base::is.na(.data[["check_id"]])) |>
  dplyr::select(
    "continent_id",
    "covariate_scope",
    "check_id",
    recomputed_value = "estimate"
  ) |>
  dplyr::bind_rows(
    data_june_covariates |>
      dplyr::filter(.data[["method"]] == "shared") |>
      dplyr::distinct(
        .data[["continent_id"]],
        .data[["covariate_scope"]],
        .data[["r_squared"]]
      ) |>
      dplyr::mutate(check_id = "r_squared") |>
      dplyr::rename(recomputed_value = "r_squared")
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

data_recomputed_pairs <-
  data_june_similarity |>
  dplyr::filter(
    .data[["method"]] == "shared",
    .data[["continent_id"]] == "europe",
    .data[["age_1"]] == 500,
    .data[["age_2"]] %in% base::c(1000, 1500)
  ) |>
  dplyr::mutate(
    pair_label = stringr::str_c(.data[["age_1"]], "_", .data[["age_2"]])
  ) |>
  dplyr::select(
    "continent_id",
    "pair_label",
    pair_similarity = "similarity",
    pair_shared_taxa = "n_shared_taxa"
  ) |>
  tidyr::pivot_longer(
    cols = base::c("pair_similarity", "pair_shared_taxa"),
    names_to = "quantity",
    values_to = "recomputed_value"
  ) |>
  dplyr::mutate(
    check_id = stringr::str_c(.data[["quantity"]], "_", .data[["pair_label"]])
  ) |>
  dplyr::select("continent_id", "check_id", "recomputed_value")

data_reproduction_check <-
  dplyr::bind_rows(
    data_recomputed_counts,
    data_recomputed_decay,
    data_recomputed_pairs
  ) |>
  dplyr::mutate(covariate_scope = NA_character_) |>
  dplyr::bind_rows(data_recomputed_covariates) |>
  dplyr::inner_join(
    data_reported_values,
    by = dplyr::join_by(check_id, continent_id),
    relationship = "many-to-one"
  ) |>
  dplyr::mutate(
    difference = .data[["recomputed_value"]] - .data[["reported_value"]],
    flag_matches_rounding = base::abs(.data[["difference"]]) <=
      .data[["tolerance"]] + 1e-12
  ) |>
  dplyr::relocate("covariate_scope", .after = "check_id") |>
  dplyr::arrange(.data[["check_id"]], .data[["continent_id"]])


#----------------------------------------------------------#
# 6. Confirm the stores were not changed and save -----
#----------------------------------------------------------#

data_checksums_after <-
  compute_store_metadata_checksums(vec_store_paths = vec_store_paths)

if (
  !base::identical(data_checksums_before, data_checksums_after)
) {
  cli::cli_abort("Target metadata of the June stores changed during the run.")
}

readr::write_csv(
  x = data_june_similarity,
  file = base::file.path(path_output, "june_temporal_slice_pair_similarity.csv")
)

readr::write_csv(
  x = data_pair_comparison,
  file = base::file.path(path_output, "june_temporal_pair_comparison.csv")
)

readr::write_csv(
  x = data_june_decay_summary,
  file = base::file.path(path_output, "june_temporal_decay_summary.csv")
)

readr::write_csv(
  x = data_june_covariates,
  file = base::file.path(path_output, "june_temporal_covariate_models.csv")
)

readr::write_csv(
  x = data_reproduction_check,
  file = base::file.path(path_output, "june_temporal_reproduction_check.csv")
)

base::print(data_june_status)
base::print(stringr::str_glue("Rarefied subset size: {n_rarefied_taxa_june}"))
base::print(data_pair_comparison, width = Inf)
base::print(data_june_decay_summary, width = Inf)
base::print(data_reproduction_check, n = Inf, width = Inf)
