#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#   Analyse the recovery refits of covariance-penalised models
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Reads the refit store of run_association_recovery.R and writes:
#   - the ceiling of every refitted model under each recovery variant,
#     with the strength of its matrix and the production CV gap between
#     no covariance penalty and the selected penalty;
#   - the counts of sound, usable and noise-dominated models per axis;
#   - the temporal decay what-if: the decay refitted with the recovered
#     slices added to the unpenalised ones, per variant, uncorrected and
#     ceiling-corrected, beside the unpenalised slices alone;
#   - the coverage of the nested-extent comparisons before and after
#     recovery;
#   - two figures (ceiling against site count, decay curves).
#   The profile is the first command-line argument (default
#   project_paleo_association_recovery; the smoke profile checks the code
#   and writes to the scratch folder).
#
# Settings frozen before the full run:
#   - a model is recovered under a variant when its median ceiling on the
#     decision statistic is at least threshold_sound, at least
#     min_seeds_converged seed replicates converged, and its refit with
#     the production seed converged; that refit stands for the model;
#   - each variant is applied to the whole axis; no per-model choice;
#   - the ceiling correction and the decay fit are those of the ceiling
#     analysis; unpenalised slices keep the ceilings of the ceiling
#     store, measured or interpolated in log(site count) among the
#     unpenalised slices only, in every slice set; recovered slices take
#     their own measured ceiling.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

source(
  here::here("R/___setup_project___.R")
)

vec_arguments <-
  base::commandArgs(trailingOnly = TRUE)

profile_id <-
  if (
    base::length(vec_arguments) == 0L
  ) {
    "project_paleo_association_recovery"
  } else {
    vec_arguments[[1L]]
  }

Sys.setenv(R_CONFIG_ACTIVE = profile_id)

config_association_recovery <-
  load_active_config_value("association_recovery")

config_association_recovery_analysis <-
  load_active_config_value("association_recovery_analysis")

path_store <-
  resolve_pipeline_store_path(
    pipeline_script = here::here(
      "R/Pipelines/pipeline_paleo_association_recovery.R"
    ),
    target_store = load_active_config_value("target_store")
  )

flag_smoke <-
  stringr::str_detect(profile_id, "_smoke$")

# The smoke profile writes to the scratch folder, never to Outputs/.
path_output_tables <-
  if (
    flag_smoke
  ) {
    here::here("Data/Temp/association_recovery_smoke")
  } else {
    here::here("Outputs/Tables")
  }

path_output_figures <-
  if (
    flag_smoke
  ) {
    here::here("Data/Temp/association_recovery_smoke")
  } else {
    here::here("Outputs/Figures/Association_recovery")
  }

base::dir.create(
  path = path_output_tables,
  showWarnings = FALSE,
  recursive = TRUE
)
base::dir.create(
  path = path_output_figures,
  showWarnings = FALSE,
  recursive = TRUE
)

tag_date <-
  base::format(base::Sys.Date(), "%Y-%m-%d")

list_decision_rule <-
  purrr::chuck(config_association_recovery, "decision_rule")

statistic_decision <-
  purrr::chuck(list_decision_rule, "statistic")

vec_variants <-
  purrr::chuck(config_association_recovery, "design", "variants") |>
  base::names()

list_pair_settings <-
  purrr::chuck(config_association_recovery_analysis, "temporal_pairs")

list_decay_settings <-
  purrr::chuck(config_association_recovery_analysis, "decay")

list_coverage_settings <-
  purrr::chuck(config_association_recovery_analysis, "nested_coverage")

vec_methods_decay <-
  base::c("union_zero", "shared")

graphical_options <-
  load_active_config_value(value = "graphical")

config_manuscript <-
  resolve_manuscript_graphical_options(graphical_options = graphical_options)


#----------------------------------------------------------#
# 1. Load the refit store and the production records -----
#----------------------------------------------------------#

list_store_tables <-
  base::c(
    ceiling_summary = "data_association_recovery_ceiling_summary",
    ceiling_summary_pooled = "data_association_recovery_ceiling_summary_pooled",
    matrix_strength = "data_association_recovery_matrix_strength",
    replicate_pairs = "data_association_recovery_pairs"
  ) |>
  purrr::map(
    .f = ~ targets::tar_read_raw(name = .x, store = path_store)
  )

# Every record with its matrix: the refits enter the what-if analyses.
data_recovery_records <-
  targets::tar_read_raw(
    name = "data_association_recovery_records",
    store = path_store
  )

# The pinned production records the design was built from.
data_source_records <-
  qs2::qs_read(
    file = here::here(
      purrr::chuck(config_association_recovery, "source_records_file")
    )
  )

data_source_records_fitted <-
  data_source_records |>
  dplyr::filter(
    .data[["record_status"]] == "fitted",
    .data[["resolution_id"]] == purrr::chuck(
      config_association_recovery,
      "design",
      "selection",
      "resolution_id"
    )
  )

# The ceilings of the unpenalised models, measured in the ceiling store.
data_ceiling_production <-
  targets::tar_read_raw(
    name = "data_association_ceiling_summary",
    store = here::here(
      purrr::chuck(config_association_recovery_analysis, "ceiling_record_store")
    )
  )


#----------------------------------------------------------#
# 2. Production CV gap of the penalised models -----
#----------------------------------------------------------#

# For a model whose penalty was chosen by its own CV, the CV score of the
#   selected candidate against the candidate with the same coefficient and
#   spatial penalties but no covariance penalty. A ceiling measures
#   stability, not overfitting; this gap says how much the penalty helped
#   prediction. Models whose penalty came from a tier or a donor have no
#   own CV and get `NA`.
data_models_penalised <-
  data_source_records_fitted |>
  dplyr::filter(
    .data[["record_id"]] %in%
      dplyr::pull(purrr::chuck(list_store_tables, "ceiling_summary"),
        "source_model_id"
      )
  ) |>
  dplyr::select(
    "record_id",
    "store_path",
    "related_target_suffix",
    "candidate_id",
    "regularization_source"
  )

data_cv_gap <-
  data_models_penalised |>
  dplyr::mutate(
    data_candidate_scores = purrr::pmap(
      .l = base::list(
        .data[["store_path"]],
        .data[["related_target_suffix"]],
        .data[["regularization_source"]]
      ),
      .f = ~ if (
        ..3 != "unit_cv"
      ) {
        NULL
      } else {
        targets::tar_read_raw(
          name = stringr::str_c(
            "data_sjsdm_candidate_repeat_summary_",
            ..2
          ),
          store = here::here(..1)
        ) |>
          dplyr::summarise(
            nll_per_response = base::mean(
              .data[["negative_log_likelihood_per_response"]]
            ),
            n_repeats = dplyr::n(),
            .by = base::c(
              "candidate_id",
              "lambda_cov",
              "lambda_coef",
              "lambda_spatial"
            )
          )
      }
    ),
    data_gap = purrr::map2(
      .x = .data[["data_candidate_scores"]],
      .y = .data[["candidate_id"]],
      .f = ~ if (
        base::is.null(.x)
      ) {
        tibble::tibble(
          nll_selected = NA_real_,
          nll_no_cov_penalty = NA_real_,
          n_repeats_selected = NA_integer_,
          n_repeats_no_cov_penalty = NA_integer_
        )
      } else {
        data_selected <-
          dplyr::filter(.x, .data[["candidate_id"]] == .y)

        data_unpenalised <-
          dplyr::filter(
            .x,
            .data[["lambda_cov"]] == 0,
            .data[["lambda_coef"]] == data_selected[["lambda_coef"]],
            .data[["lambda_spatial"]] == data_selected[["lambda_spatial"]]
          )

        tibble::tibble(
          nll_selected = data_selected[["nll_per_response"]],
          nll_no_cov_penalty = dplyr::first(
            data_unpenalised[["nll_per_response"]],
            default = NA_real_
          ),
          n_repeats_selected = data_selected[["n_repeats"]],
          n_repeats_no_cov_penalty = dplyr::first(
            data_unpenalised[["n_repeats"]],
            default = NA_integer_
          )
        )
      }
    )
  ) |>
  dplyr::select("record_id", "regularization_source", "data_gap") |>
  tidyr::unnest(cols = "data_gap") |>
  # Positive: the covariance penalty lowered the out-of-fold negative
  #   log-likelihood per response.
  dplyr::mutate(
    cv_gap_nll = .data[["nll_no_cov_penalty"]] - .data[["nll_selected"]]
  )


#----------------------------------------------------------#
# 3. Ceiling table and counts per axis -----
#----------------------------------------------------------#

data_strength_production_seed <-
  data_recovery_records |>
  dplyr::filter(.data[["replicate_type"]] == "production_seed") |>
  dplyr::select(
    "record_id",
    "source_model_id",
    "regularization_variant",
    flag_converged_production_seed = "flag_converged"
  ) |>
  dplyr::left_join(
    purrr::chuck(list_store_tables, "matrix_strength"),
    by = dplyr::join_by("record_id"),
    relationship = "one-to-one"
  ) |>
  dplyr::select(-"record_id")

# The strength of the stored production matrix, for comparison.
data_strength_production <-
  data_source_records_fitted |>
  dplyr::filter(
    .data[["record_id"]] %in% dplyr::pull(data_models_penalised, "record_id")
  ) |>
  summarise_association_matrix_strength(
    threshold_abs_correlation = purrr::chuck(
      list_decision_rule,
      "threshold_abs_correlation"
    )
  ) |>
  dplyr::rename_with(
    .fn = ~ stringr::str_c(.x, "_production"),
    .cols = -"record_id"
  )

data_ceiling_table <-
  purrr::chuck(list_store_tables, "ceiling_summary") |>
  dplyr::left_join(
    data_source_records_fitted |>
      dplyr::select(
        source_model_id = "record_id",
        "n_sites",
        "n_taxa",
        lambda_cov_production = "lambda_cov",
        alpha_cov_production = "alpha_cov"
      ),
    by = dplyr::join_by("source_model_id"),
    relationship = "many-to-one"
  ) |>
  dplyr::left_join(
    data_strength_production_seed,
    by = dplyr::join_by("source_model_id", "regularization_variant"),
    relationship = "many-to-one"
  ) |>
  dplyr::left_join(
    data_strength_production,
    by = dplyr::join_by("source_model_id" == "record_id"),
    relationship = "many-to-one"
  ) |>
  dplyr::left_join(
    dplyr::select(data_cv_gap, -"regularization_source"),
    by = dplyr::join_by("source_model_id" == "record_id"),
    relationship = "many-to-one"
  ) |>
  dplyr::mutate(
    flag_recovered = .data[["method"]] == statistic_decision &
      .data[["regularization_variant"]] %in% vec_variants &
      !base::is.na(.data[["ceiling_median"]]) &
      .data[["ceiling_median"]] >=
        purrr::chuck(list_decision_rule, "threshold_sound") &
      .data[["n_seed_replicates"]] >=
        purrr::chuck(list_decision_rule, "min_seeds_converged") &
      dplyr::coalesce(.data[["flag_converged_production_seed"]], FALSE)
  ) |>
  dplyr::arrange(
    .data[["stage"]],
    .data[["continent_id"]],
    .data[["source_model_id"]],
    .data[["regularization_variant"]],
    .data[["method"]]
  )

# The pass-through controls refit the production regularisation through
#   the recovery wrapper and must reproduce the stored production matrix
#   exactly; otherwise the override changes more than the penalty.
vec_control_similarity <-
  purrr::chuck(list_store_tables, "ceiling_summary") |>
  dplyr::filter(.data[["regularization_variant"]] == "production") |>
  dplyr::pull("similarity_production_seed_check")

assertthat::assert_that(
  base::length(vec_control_similarity) > 0L,
  base::isTRUE(
    base::all.equal(
      vec_control_similarity,
      base::rep(1, base::length(vec_control_similarity))
    )
  ),
  msg = "A pass-through control does not reproduce its production matrix."
)

data_axis_counts <-
  data_ceiling_table |>
  dplyr::filter(
    .data[["method"]] == statistic_decision,
    .data[["regularization_variant"]] %in% vec_variants
  ) |>
  dplyr::summarise(
    n_models = dplyr::n(),
    n_sound = base::sum(.data[["ceiling_band"]] == "sound", na.rm = TRUE),
    n_usable = base::sum(.data[["ceiling_band"]] == "usable", na.rm = TRUE),
    n_noise_dominated = base::sum(
      .data[["ceiling_band"]] == "noise_dominated",
      na.rm = TRUE
    ),
    n_no_ceiling = base::sum(base::is.na(.data[["ceiling_median"]])),
    n_recovered = base::sum(.data[["flag_recovered"]]),
    .by = base::c("regularization_variant", "stage", "continent_id")
  ) |>
  dplyr::arrange(
    .data[["regularization_variant"]],
    .data[["stage"]],
    .data[["continent_id"]]
  )


#----------------------------------------------------------#
# 4. Record sets of each variant -----
#----------------------------------------------------------#

# The ceiling summary in the form the record-set rule reads.
data_ceiling_for_rule <-
  purrr::chuck(list_store_tables, "ceiling_summary") |>
  dplyr::filter(.data[["regularization_variant"]] %in% vec_variants)

data_refit_records <-
  data_recovery_records |>
  dplyr::filter(.data[["regularization_variant"]] %in% vec_variants)

# One record set per variant, plus the unpenalised models alone (the
#   current analysis), for the temporal and the spatial axis.
list_record_sets <-
  base::list(
    temporal = data_source_records_fitted |>
      dplyr::filter(.data[["model_family"]] == "paleo_temporal"),
    spatial = data_source_records_fitted |>
      dplyr::filter(.data[["model_family"]] == "paleo_spatial")
  ) |>
  purrr::map(
    .f = ~ {
      data_production <- .x

      vec_variants |>
        rlang::set_names() |>
        purrr::map(
          .f = ~ build_association_recovery_record_set(
            data_production_records = data_production,
            data_recovery_records = data_refit_records,
            data_ceiling_summary = data_ceiling_for_rule,
            regularization_variant = .x,
            statistic = statistic_decision,
            threshold_sound = purrr::chuck(
              list_decision_rule,
              "threshold_sound"
            ),
            min_seeds_converged = purrr::chuck(
              list_decision_rule,
              "min_seeds_converged"
            )
          )
        ) |>
        purrr::list_assign(
          unpenalised_only = data_production |>
            dplyr::filter(.data[["lambda_cov"]] == 0) |>
            dplyr::mutate(recovery_status = "production_unpenalised")
        )
    }
  )

# The recovery flag of the ceiling table and the record-set rule must
#   select the same models, because the tables report the one and the
#   what-if analyses use the other.
data_recovered_by_rule <-
  list_record_sets |>
  purrr::map(
    .f = ~ .x |>
      purrr::keep_at(vec_variants) |>
      purrr::list_rbind(names_to = "regularization_variant")
  ) |>
  purrr::list_rbind() |>
  dplyr::filter(.data[["recovery_status"]] == "recovered") |>
  dplyr::select(
    "regularization_variant",
    source_model_id = "record_id"
  ) |>
  dplyr::distinct()

data_recovered_by_flag <-
  data_ceiling_table |>
  dplyr::filter(.data[["flag_recovered"]]) |>
  dplyr::select("regularization_variant", "source_model_id") |>
  dplyr::distinct()

assertthat::assert_that(
  base::nrow(
    dplyr::anti_join(
      data_recovered_by_rule,
      data_recovered_by_flag,
      by = dplyr::join_by("regularization_variant", "source_model_id")
    )
  ) == 0L,
  base::nrow(
    dplyr::anti_join(
      data_recovered_by_flag,
      data_recovered_by_rule,
      by = dplyr::join_by("regularization_variant", "source_model_id")
    )
  ) == 0L,
  msg = "The recovery flag and the record-set rule select different models."
)


#----------------------------------------------------------#
# 5. Temporal decay what-if -----
#----------------------------------------------------------#

# The continents with a measured ceiling; Northern Asia has none, its
#   slices sharing too few taxa.
vec_continents_measured <-
  data_ceiling_production |>
  dplyr::filter(.data[["model_family"]] == "paleo_temporal") |>
  dplyr::pull("continent_id") |>
  base::unique()

n_workers <-
  base::min(
    purrr::chuck(list_pair_settings, "max_workers"),
    future::availableCores(omit = 2L)
  )

future::plan(strategy = future::multisession, workers = n_workers)

# Pairs of every slice set. Pairs of two unpenalised slices are the same
#   in every set, so they are computed once, in the unpenalised set; a
#   variant set computes only the pairs that include a recovered slice.
data_temporal_similarity <-
  purrr::chuck(list_record_sets, "temporal") |>
  purrr::imap(
    .f = ~ {
      data_records_set <-
        dplyr::filter(.x, .data[["continent_id"]] %in% vec_continents_measured)

      vec_recovered_ids <-
        data_records_set |>
        dplyr::filter(.data[["recovery_status"]] == "recovered") |>
        dplyr::pull("record_id")

      data_pairs_set <-
        build_association_pair_table(
          data_records = data_records_set,
          vec_group_columns = "continent_id",
          separation_column = "age",
          min_shared_taxa = purrr::chuck(list_pair_settings, "min_shared_taxa")
        ) |>
        dplyr::mutate(
          flag_recovered_in_pair = .data[["record_id_1"]] %in%
            vec_recovered_ids |
            .data[["record_id_2"]] %in% vec_recovered_ids
        )

      data_pairs_to_compute <-
        if (
          .y == "unpenalised_only"
        ) {
          data_pairs_set
        } else {
          dplyr::filter(data_pairs_set, .data[["flag_recovered_in_pair"]])
        }

      if (
        base::nrow(data_pairs_to_compute) == 0L
      ) {
        return(NULL)
      }

      vec_methods_decay |>
        purrr::map(
          .f = ~ compute_association_pair_similarity(
            data_pairs = data_pairs_to_compute,
            data_records = data_records_set,
            method = .x,
            min_shared_taxa = purrr::chuck(
              list_pair_settings,
              "min_shared_taxa"
            ),
            n_permutations = purrr::chuck(list_pair_settings, "n_permutations"),
            seed = purrr::chuck(list_pair_settings, "seed")
          )
        ) |>
        purrr::list_rbind()
    }
  )

future::plan(strategy = future::sequential)

data_pairs_unpenalised <-
  purrr::chuck(data_temporal_similarity, "unpenalised_only")

# Each set: the unpenalised pairs plus the pairs with a recovered slice.
data_whatif_pairs <-
  base::c("unpenalised_only", vec_variants) |>
  rlang::set_names() |>
  purrr::map(
    .f = ~ dplyr::bind_rows(
      data_pairs_unpenalised,
      if (
        .x == "unpenalised_only"
      ) {
        NULL
      } else {
        purrr::pluck(data_temporal_similarity, .x)
      }
    )
  ) |>
  purrr::list_rbind(names_to = "slice_set") |>
  dplyr::filter(.data[["flag_comparable"]]) |>
  dplyr::mutate(
    flag_recovered_in_pair = dplyr::coalesce(
      .data[["flag_recovered_in_pair"]],
      FALSE
    )
  )

# The unpenalised-only set is corrected with the ceilings of the ceiling
#   store alone, measured or interpolated among unpenalised slices.
data_corrected_unpenalised <-
  compute_association_ceiling_correction(
    data_pairs = data_whatif_pairs |>
      dplyr::filter(.data[["slice_set"]] == "unpenalised_only") |>
      dplyr::select(-"slice_set"),
    data_ceiling_slices = data_ceiling_production |>
      dplyr::filter(
        .data[["model_family"]] == "paleo_temporal",
        .data[["covariance_penalty"]] == "unpenalised",
        .data[["method"]] %in% vec_methods_decay
      ) |>
      dplyr::select(
        "continent_id",
        "method",
        "age",
        ceiling = "ceiling_median"
      )
  )

# The ceiling of every unpenalised slice as resolved there. The variant
#   sets reuse these values, so the recovered slices do not enter the
#   interpolation of unpenalised slices and every set corrects the
#   unpenalised pairs identically.
data_ceiling_unpenalised <-
  dplyr::bind_rows(
    dplyr::select(
      data_corrected_unpenalised,
      "continent_id",
      "method",
      age = "age_1",
      ceiling = "ceiling_1",
      ceiling_source = "ceiling_source_1"
    ),
    dplyr::select(
      data_corrected_unpenalised,
      "continent_id",
      "method",
      age = "age_2",
      ceiling = "ceiling_2",
      ceiling_source = "ceiling_source_2"
    )
  ) |>
  dplyr::distinct()

assertthat::assert_that(
  !base::anyDuplicated(
    dplyr::select(data_ceiling_unpenalised, "continent_id", "method", "age")
  ),
  msg = "An unpenalised slice has more than one resolved ceiling."
)

# Each variant set: the resolved unpenalised ceilings plus the measured
#   ceilings of the slices recovered under that variant.
data_corrected_variants <-
  vec_variants |>
  rlang::set_names() |>
  purrr::map(
    .f = ~ {
      variant <- .x

      data_ceiling_variant <-
        dplyr::bind_rows(
          dplyr::select(data_ceiling_unpenalised, -"ceiling_source"),
          data_ceiling_table |>
            dplyr::filter(
              .data[["stage"]] == "temporal",
              .data[["regularization_variant"]] == variant,
              .data[["method"]] %in% vec_methods_decay
            ) |>
            dplyr::semi_join(
              data_ceiling_table |>
                dplyr::filter(.data[["flag_recovered"]]),
              by = dplyr::join_by("source_model_id", "regularization_variant")
            ) |>
            dplyr::select(
              "continent_id",
              "method",
              "age",
              ceiling = "ceiling_median"
            )
        )

      compute_association_ceiling_correction(
        data_pairs = data_whatif_pairs |>
          dplyr::filter(.data[["slice_set"]] == variant) |>
          dplyr::select(-"slice_set"),
        data_ceiling_slices = data_ceiling_variant
      )
    }
  ) |>
  purrr::list_rbind(names_to = "slice_set")

# Within a variant set every slice ceiling is passed as measured; the
#   source of an unpenalised slice is the one resolved above.
data_ceiling_source_lookup <-
  dplyr::select(
    data_ceiling_unpenalised,
    "continent_id",
    "method",
    "age",
    ceiling_source_lookup = "ceiling_source"
  )

data_whatif_corrected <-
  dplyr::bind_rows(
    dplyr::mutate(data_corrected_unpenalised, slice_set = "unpenalised_only"),
    data_corrected_variants |>
      dplyr::left_join(
        dplyr::rename(
          data_ceiling_source_lookup,
          age_1 = "age",
          ceiling_source_lookup_1 = "ceiling_source_lookup"
        ),
        by = dplyr::join_by("continent_id", "method", "age_1"),
        relationship = "many-to-one"
      ) |>
      dplyr::left_join(
        dplyr::rename(
          data_ceiling_source_lookup,
          age_2 = "age",
          ceiling_source_lookup_2 = "ceiling_source_lookup"
        ),
        by = dplyr::join_by("continent_id", "method", "age_2"),
        relationship = "many-to-one"
      ) |>
      dplyr::mutate(
        ceiling_source_1 = dplyr::coalesce(
          .data[["ceiling_source_lookup_1"]],
          .data[["ceiling_source_1"]]
        ),
        ceiling_source_2 = dplyr::coalesce(
          .data[["ceiling_source_lookup_2"]],
          .data[["ceiling_source_2"]]
        )
      ) |>
      dplyr::select(
        -"ceiling_source_lookup_1",
        -"ceiling_source_lookup_2"
      )
  ) |>
  dplyr::relocate("slice_set")

# A pair of two unpenalised slices must be corrected identically in
#   every set.
data_check_unpenalised_pairs <-
  data_whatif_corrected |>
  dplyr::filter(!.data[["flag_recovered_in_pair"]]) |>
  dplyr::summarise(
    n_values = dplyr::n_distinct(.data[["similarity_corrected"]]),
    .by = base::c("record_id_1", "record_id_2", "method")
  )

assertthat::assert_that(
  base::all(dplyr::pull(data_check_unpenalised_pairs, "n_values") == 1L),
  msg = "Unpenalised pairs are corrected differently between slice sets."
)

# The decay of each set, uncorrected and ceiling-corrected, fitted as in
#   the ceiling analysis.
data_whatif_decay <-
  data_whatif_corrected |>
  dplyr::mutate(
    uncorrected = .data[["similarity"]],
    ceiling_corrected = .data[["similarity_corrected"]]
  ) |>
  tidyr::pivot_longer(
    cols = base::c("uncorrected", "ceiling_corrected"),
    names_to = "similarity_scale",
    values_to = "similarity_scaled"
  ) |>
  dplyr::mutate(similarity = .data[["similarity_scaled"]]) |>
  tidyr::nest(
    data_pairs = -base::c(
      "slice_set",
      "continent_id",
      "method",
      "similarity_scale"
    )
  ) |>
  dplyr::mutate(
    data_decay_fit = purrr::map(
      .x = .data[["data_pairs"]],
      .f = ~ fit_association_decay(
        data_pairs = .x,
        min_separation = purrr::chuck(list_decay_settings, "min_separation")
      )
    ),
    data_decay_bootstrap = purrr::map(
      .x = .data[["data_pairs"]],
      .f = ~ compute_association_bootstrap(
        data_pairs = .x,
        fit_function = fit_association_decay,
        n_bootstrap = purrr::chuck(list_decay_settings, "n_bootstrap"),
        seed = purrr::chuck(list_decay_settings, "seed"),
        min_separation = purrr::chuck(list_decay_settings, "min_separation")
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
        min_separation = purrr::chuck(list_decay_settings, "min_separation"),
        vec_long_separation_range = purrr::chuck(
          list_decay_settings,
          "long_separation_range"
        ),
        min_share_bootstrap_converged = purrr::chuck(
          list_decay_settings,
          "min_share_bootstrap_converged"
        ),
        min_half_lives_spanned = purrr::chuck(
          list_decay_settings,
          "min_half_lives_spanned"
        )
      )
    ),
    data_decay_curve = purrr::pmap(
      .l = base::list(
        .data[["data_pairs"]],
        .data[["data_decay_fit"]],
        .data[["data_decay_bootstrap"]]
      ),
      .f = ~ predict_association_decay(
        data_decay_fit = ..2,
        data_decay_bootstrap = ..3,
        vec_separation = base::seq(
          from = 0,
          to = base::max(dplyr::pull(..1, "separation")),
          by = purrr::chuck(list_decay_settings, "curve_step")
        )
      )
    ),
    n_slices = purrr::map_int(
      .x = .data[["data_pairs"]],
      .f = ~ base::length(
        base::unique(base::c(.x[["record_id_1"]], .x[["record_id_2"]]))
      )
    ),
    n_pairs_with_recovered = purrr::map_int(
      .x = .data[["data_pairs"]],
      .f = ~ base::sum(.x[["flag_recovered_in_pair"]])
    )
  )

data_whatif_decay_summary <-
  data_whatif_decay |>
  dplyr::select(
    "slice_set",
    "continent_id",
    "method",
    "similarity_scale",
    "n_slices",
    "n_pairs_with_recovered",
    "data_decay_summary"
  ) |>
  tidyr::unnest(cols = "data_decay_summary") |>
  dplyr::arrange(
    .data[["continent_id"]],
    .data[["method"]],
    .data[["similarity_scale"]],
    .data[["slice_set"]]
  )

data_whatif_decay_curve <-
  data_whatif_decay |>
  dplyr::select(
    "slice_set",
    "continent_id",
    "method",
    "similarity_scale",
    "data_decay_curve"
  ) |>
  tidyr::unnest(cols = "data_decay_curve")

data_whatif_pairs_out <-
  data_whatif_corrected |>
  dplyr::select(
    -dplyr::any_of(base::c("vec_taxon_names", "mat_residual_correlation"))
  ) |>
  dplyr::rename(lag_years = "separation")


#----------------------------------------------------------#
# 6. Nested-extent coverage before and after recovery -----
#----------------------------------------------------------#

data_spatial_grid <-
  readr::read_csv(
    file = here::here(
      purrr::chuck(config_association_recovery_analysis, "spatial_grid_file")
    ),
    show_col_types = FALSE
  )

data_nested_coverage <-
  purrr::chuck(list_record_sets, "spatial") |>
  purrr::map(
    .f = ~ summarise_association_nested_coverage(
      data_records = .x,
      data_grid = data_spatial_grid,
      min_shared_taxa = purrr::chuck(list_coverage_settings, "min_shared_taxa"),
      max_taxa_ratio = purrr::chuck(list_coverage_settings, "max_taxa_ratio")
    )
  ) |>
  purrr::list_rbind(names_to = "record_set") |>
  dplyr::relocate("record_set", .after = "transition") |>
  dplyr::arrange(
    .data[["continent_id"]],
    .data[["transition"]],
    .data[["record_set"]]
  )


#----------------------------------------------------------#
# 7. Save the tables -----
#----------------------------------------------------------#

list_output_tables <-
  base::list(
    paleo_association_recovery_ceiling = data_ceiling_table,
    paleo_association_recovery_ceiling_pooled = purrr::chuck(
      list_store_tables,
      "ceiling_summary_pooled"
    ),
    paleo_association_recovery_axis_counts = data_axis_counts,
    paleo_association_recovery_replicate_pairs = purrr::chuck(
      list_store_tables,
      "replicate_pairs"
    ),
    paleo_association_recovery_records = data_recovery_records |>
      dplyr::select(
        -dplyr::any_of(base::c("vec_taxon_names", "mat_residual_correlation"))
      ),
    paleo_association_recovery_temporal_pairs = data_whatif_pairs_out,
    paleo_association_recovery_decay_summary = data_whatif_decay_summary,
    paleo_association_recovery_decay_curve = data_whatif_decay_curve,
    paleo_association_recovery_nested_coverage = data_nested_coverage
  )

vec_table_files <-
  list_output_tables |>
  purrr::imap_chr(
    .f = ~ {
      path_file <-
        base::file.path(
          path_output_tables,
          stringr::str_glue("{.y}_{tag_date}.csv")
        )

      readr::write_csv(x = .x, file = path_file)

      path_file
    }
  )


#----------------------------------------------------------#
# 8. Figures -----
#----------------------------------------------------------#

vec_band_thresholds <-
  base::c(
    purrr::chuck(list_decision_rule, "threshold_noise"),
    purrr::chuck(list_decision_rule, "threshold_sound")
  )

vec_palette_penalty <-
  build_manuscript_palette(domain = "covariance_penalty")

# The colours of the penalty palette, reused for the slice sets: the
#   unpenalised slices alone keep the unpenalised colour.
vec_set_colours <-
  base::c(
    unpenalised_only = purrr::chuck(vec_palette_penalty, "both_unpenalised"),
    no_penalty = purrr::chuck(vec_palette_penalty, "mixed"),
    ridge = purrr::chuck(vec_palette_penalty, "both_penalised")
  )

vec_set_labels <-
  base::c(
    unpenalised_only = "Unpenalised models only",
    no_penalty = "With recovered, no covariance penalty",
    ridge = "With recovered, ridge covariance penalty"
  )

vec_variant_labels <-
  base::c(
    no_penalty = "No covariance penalty",
    ridge = "Ridge covariance penalty"
  )

vec_stage_labels <-
  base::c(
    temporal = "Temporal slices",
    regional = "Regional units",
    local = "Local units"
  )

vec_continent_labels <-
  base::c(europe = "Europe", america = "North America")

# Ceiling of each refitted model against its site count, per variant,
#   with the frozen band thresholds.
plot_ceiling_sites <-
  data_ceiling_table |>
  dplyr::filter(
    .data[["method"]] == statistic_decision,
    .data[["regularization_variant"]] %in% vec_variants
  ) |>
  dplyr::mutate(
    stage = base::factor(
      .data[["stage"]],
      levels = base::names(vec_stage_labels)
    )
  ) |>
  ggplot2::ggplot(
    mapping = ggplot2::aes(
      x = .data[["n_sites"]],
      y = .data[["ceiling_median"]],
      colour = .data[["regularization_variant"]]
    )
  ) +
  ggplot2::facet_wrap(
    facets = ggplot2::vars(.data[["stage"]]),
    labeller = ggplot2::as_labeller(vec_stage_labels)
  ) +
  ggplot2::scale_x_log10() +
  ggplot2::scale_colour_manual(
    values = vec_set_colours,
    labels = vec_variant_labels,
    name = NULL
  ) +
  ggplot2::scale_shape_manual(
    values = base::c(`TRUE` = 16, `FALSE` = 1),
    labels = base::c(`TRUE` = "Recovered", `FALSE` = "Not recovered"),
    name = NULL
  ) +
  ggplot2::coord_cartesian(ylim = base::c(0, 1)) +
  ggplot2::labs(
    x = "Sites (log scale)",
    y = "Reproducibility ceiling (median, IQR)",
    caption = stringr::str_glue(
      "Ceiling on the {statistic_decision} similarity of seed replicates; ",
      "dashed lines: band thresholds."
    )
  ) +
  ggplot2::theme(legend.position = "bottom", legend.box = "vertical") +
  ggplot2::geom_hline(
    yintercept = vec_band_thresholds,
    linetype = "dashed",
    colour = "grey50"
  ) +
  ggplot2::geom_linerange(
    mapping = ggplot2::aes(
      ymin = .data[["ceiling_lwr_50"]],
      ymax = .data[["ceiling_upr_50"]]
    ),
    alpha = 0.5
  ) +
  ggplot2::geom_point(
    mapping = ggplot2::aes(shape = .data[["flag_recovered"]]),
    size = 2
  )

# Ceiling-corrected decay of each slice set on the decision statistic.
plot_whatif_decay <-
  data_whatif_decay_curve |>
  dplyr::filter(
    .data[["method"]] == statistic_decision,
    .data[["similarity_scale"]] == "ceiling_corrected"
  ) |>
  dplyr::mutate(
    continent_id = base::factor(
      .data[["continent_id"]],
      levels = base::names(vec_continent_labels)
    )
  ) |>
  ggplot2::ggplot(
    mapping = ggplot2::aes(
      x = .data[["separation"]] / 1000,
      y = .data[["similarity_fitted"]],
      colour = .data[["slice_set"]],
      fill = .data[["slice_set"]]
    )
  ) +
  ggplot2::facet_wrap(
    facets = ggplot2::vars(.data[["continent_id"]]),
    labeller = ggplot2::as_labeller(vec_continent_labels)
  ) +
  ggplot2::scale_colour_manual(
    values = vec_set_colours,
    labels = vec_set_labels,
    name = NULL,
    aesthetics = base::c("colour", "fill")
  ) +
  ggplot2::labs(
    x = "Lag between time slices (kyr)",
    y = stringr::str_glue(
      "Ceiling-corrected similarity ({statistic_decision})"
    ),
    caption = "Decay fitted to each slice set (95 % bootstrap interval)."
  ) +
  ggplot2::guides(
    colour = ggplot2::guide_legend(ncol = 1),
    fill = ggplot2::guide_legend(ncol = 1)
  ) +
  ggplot2::theme(legend.position = "bottom") +
  ggplot2::geom_ribbon(
    mapping = ggplot2::aes(
      ymin = .data[["lwr_95"]],
      ymax = .data[["upr_95"]]
    ),
    colour = NA,
    alpha = 0.2
  ) +
  ggplot2::geom_line()

vec_figure_files <-
  base::list(
    association_recovery_ceiling_sites = plot_ceiling_sites,
    association_recovery_decay = plot_whatif_decay
  ) |>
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


#----------------------------------------------------------#
# 9. Report -----
#----------------------------------------------------------#

cli::cli_inform(
  c(
    "v" = "Saved {base::length(vec_table_files)} tables and
    {base::length(vec_figure_files)} figure files.",
    "i" = "Tables: {path_output_tables}",
    "i" = "Figures: {path_output_figures}"
  )
)

print(data_axis_counts, n = Inf, width = Inf)

print(
  dplyr::select(
    dplyr::filter(
      data_whatif_decay_summary,
      .data[["method"]] == statistic_decision
    ),
    "slice_set",
    "continent_id",
    "similarity_scale",
    "n_slices",
    "s0",
    "floor",
    "half_life",
    "half_life_lwr_95",
    "half_life_upr_95",
    "flag_identifiable"
  ),
  n = Inf,
  width = Inf
)

print(data_nested_coverage, n = Inf, width = Inf)
