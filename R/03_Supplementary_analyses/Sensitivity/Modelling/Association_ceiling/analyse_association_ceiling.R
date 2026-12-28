#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#   Analyse the reproducibility ceiling of association matrices
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Reads the refit store of run_association_ceiling.R, writes
#   the ceiling and matrix-size tables, and refits the temporal decay on
#   ceiling-corrected similarities, for all fitted slices and for the
#   slices without a covariance penalty. The decay is supplementary: it is
#   not corrected for the sites that slices share (synthesis component 07
#   is). Run it after synthesis component 06, whose latest tables it reads.
#   The profile is the first command-line argument (default
#   project_paleo_association_ceiling; the smoke profile checks the code).
#
# Settings agreed on 2026-12-20, and on 2026-12-25 for the ridge slices:
#   - the correction is similarity / sqrt(ceiling_1 * ceiling_2);
#   - unreplicated slices without a covariance penalty get a ceiling
#     interpolated linearly in log(site count) between the replicated
#     slices of their continent, held at the nearest measured value
#     outside that range;
#   - a ridge slice takes the ceiling measured on its own ridge refits
#     (store of the profile project_paleo_penalised_ridge) and does not
#     enter that interpolation;
#   - ceiling uncertainty is reported as a range, not propagated;
#   - the decay fit, bootstrap and identifiability rule are those of the
#     temporal association analysis (synthesis component 06).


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
    "project_paleo_association_ceiling"
  } else {
    vec_arguments[[1L]]
  }

Sys.setenv(R_CONFIG_ACTIVE = profile_id)

config_association_ceiling <-
  load_active_config_value("association_ceiling")

path_store <-
  resolve_pipeline_store_path(
    pipeline_script = here::here(
      "R/Pipelines/pipeline_paleo_association_ceiling.R"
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
    here::here("Data/Temp/association_ceiling_smoke")
  } else {
    here::here("Outputs/Tables")
  }

path_output_figures <-
  if (
    flag_smoke
  ) {
    here::here("Data/Temp/association_ceiling_smoke")
  } else {
    here::here("Outputs/Figures/Association_ceiling")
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

config_association_ceiling_analysis <-
  load_active_config_value("association_ceiling_analysis")

# Identical to synthesis component 06 (temporal association decay).
list_decay_settings <-
  purrr::chuck(config_association_ceiling_analysis, "decay")

statistic_decision <-
  purrr::chuck(config_association_ceiling, "decision_rule", "statistic")

graphical_options <-
  load_active_config_value(value = "graphical")

config_manuscript <-
  resolve_manuscript_graphical_options(graphical_options = graphical_options)


#----------------------------------------------------------#
# 1. Load the refit summaries -----
#----------------------------------------------------------#

list_store_tables <-
  base::c(
    ceiling_summary = "data_association_ceiling_summary",
    ceiling_summary_pooled = "data_association_ceiling_summary_pooled",
    matrix_size = "data_association_matrix_size_summary",
    subset_similarity = "data_association_subset_similarity",
    replicate_pairs = "data_association_replicate_pairs"
  ) |>
  purrr::map(
    .f = ~ targets::tar_read_raw(name = .x, store = path_store)
  )

# The refit records without their matrices, for provenance.
data_replicate_records <-
  targets::tar_read_raw(
    name = "data_association_replicate_records",
    store = path_store
  ) |>
  dplyr::select(
    -dplyr::any_of(base::c("vec_taxon_names", "mat_residual_correlation"))
  ) |>
  # The penalty label from the configuration decides which slices enter
  #   the verdict; it must agree with the penalty each model selected.
  validate_association_ceiling_penalty_labels()

data_replicate_pairs_typed <-
  purrr::chuck(list_store_tables, "replicate_pairs") |>
  dplyr::select(
    "source_model_id",
    "record_id_1",
    "record_id_2",
    "method",
    "similarity",
    "null_upr_95"
  ) |>
  dplyr::left_join(
    data_replicate_records |>
      dplyr::select(
        "record_id",
        replicate_type_1 = "replicate_type",
        flag_converged_1 = "flag_converged"
      ),
    by = dplyr::join_by("record_id_1" == "record_id"),
    relationship = "many-to-one"
  ) |>
  dplyr::left_join(
    data_replicate_records |>
      dplyr::select(
        "record_id",
        replicate_type_2 = "replicate_type",
        flag_converged_2 = "flag_converged"
      ),
    by = dplyr::join_by("record_id_2" == "record_id"),
    relationship = "many-to-one"
  )


#----------------------------------------------------------#
# 2. Ceiling-corrected temporal decay -----
#----------------------------------------------------------#

data_temporal_pairs <-
  resolve_latest_dated_file_path(
    file_name_base = "paleo_temporal_association_pairs",
    path_directory = here::here("Outputs/Tables"),
    file_extension = "csv"
  ) |>
  readr::read_csv(show_col_types = FALSE) |>
  dplyr::rename(separation = "lag_years")

# The ceilings of the slices without a covariance penalty. The penalised
#   contrast of this store (half-lasso) is not used for the correction.
data_ceiling_slices <-
  purrr::chuck(list_store_tables, "ceiling_summary") |>
  dplyr::filter(
    .data[["model_family"]] == "paleo_temporal",
    .data[["covariance_penalty"]] == "unpenalised"
  ) |>
  dplyr::select(
    "continent_id",
    "method",
    "age",
    ceiling = "ceiling_median"
  )

vec_continents_measured <-
  base::unique(dplyr::pull(data_ceiling_slices, "continent_id"))

# The ceilings of the ridge slices, each measured on its own refits.
data_ceiling_ridge <-
  targets::tar_read_raw(
    name = "data_penalised_ridge_ceiling_summary",
    store = resolve_pipeline_store_path(
      pipeline_script = here::here(
        "R/Pipelines/pipeline_paleo_penalised_ridge.R"
      ),
      target_store = load_config_value(
        config_id = "project_paleo_penalised_ridge",
        value = "target_store"
      )
    )
  ) |>
  dplyr::filter(
    .data[["model_family"]] == "paleo_temporal",
    .data[["regularization_variant"]] == "ridge"
  ) |>
  dplyr::select(
    "continent_id",
    "method",
    "age",
    ceiling = "ceiling_median"
  )

data_pairs_comparable <-
  data_temporal_pairs |>
  dplyr::filter(
    .data[["flag_comparable"]],
    .data[["method"]] %in% dplyr::pull(data_ceiling_slices, "method"),
    .data[["continent_id"]] %in% vec_continents_measured
  )

vec_slice_sets <-
  base::c("all_fitted", "unpenalised")

data_pairs_corrected <-
  vec_slice_sets |>
  purrr::map(
    .f = ~ compute_association_ridge_ceiling_correction(
      data_pairs = dplyr::filter(
        data_pairs_comparable,
        .data[["slice_set"]] == .x
      ),
      data_ceiling_unpenalised = data_ceiling_slices,
      data_ceiling_ridge = data_ceiling_ridge
    )
  ) |>
  purrr::list_rbind()

# The decay of the corrected similarities, fitted exactly as the
#   uncorrected decay of component 06.
data_corrected_decay <-
  data_pairs_corrected |>
  dplyr::mutate(
    similarity_uncorrected = .data[["similarity"]],
    similarity = .data[["similarity_corrected"]]
  ) |>
  tidyr::nest(
    data_pairs = -base::c("continent_id", "slice_set", "method")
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
    )
  )

data_corrected_decay_summary <-
  data_corrected_decay |>
  dplyr::select(
    "continent_id",
    "slice_set",
    "method",
    "data_decay_summary"
  ) |>
  tidyr::unnest(cols = "data_decay_summary") |>
  dplyr::mutate(similarity_scale = "ceiling_corrected", .after = "method") |>
  # The decay settings, as in the uncorrected rows; no rarefied mode is
  #   corrected, so `n_rarefied_taxa` stays empty.
  dplyr::mutate(
    min_separation = purrr::chuck(list_decay_settings, "min_separation"),
    n_rarefied_taxa = NA_real_,
    min_share_bootstrap_converged = purrr::chuck(
      list_decay_settings,
      "min_share_bootstrap_converged"
    ),
    min_half_lives_spanned = purrr::chuck(
      list_decay_settings,
      "min_half_lives_spanned"
    )
  )

data_uncorrected_decay_summary <-
  resolve_latest_dated_file_path(
    file_name_base = "paleo_temporal_association_decay_summary",
    path_directory = here::here("Outputs/Tables"),
    file_extension = "csv"
  ) |>
  readr::read_csv(show_col_types = FALSE) |>
  dplyr::filter(
    .data[["continent_id"]] %in% vec_continents_measured,
    .data[["method"]] %in% dplyr::pull(data_ceiling_slices, "method")
  ) |>
  dplyr::mutate(similarity_scale = "uncorrected", .after = "method")

data_decay_comparison <-
  dplyr::bind_rows(
    data_uncorrected_decay_summary,
    data_corrected_decay_summary
  ) |>
  dplyr::arrange(
    .data[["continent_id"]],
    .data[["slice_set"]],
    .data[["method"]],
    .data[["similarity_scale"]]
  )

# The loss of similarity per kyr over a fixed window of lags, not
#   corrected for shared sites. The half-life stands beside it, but
#   depends on the fitted floor and does not measure the loss by itself.
data_corrected_decay_loss <-
  data_corrected_decay |>
  dplyr::mutate(
    data_decay_loss = purrr::pmap(
      .l = base::list(
        .data[["data_pairs"]],
        .data[["data_decay_fit"]],
        .data[["data_decay_bootstrap"]]
      ),
      .f = ~ compute_association_decay_loss(
        data_pairs = ..1,
        data_decay_fit = ..2,
        data_decay_bootstrap = ..3,
        min_separation = purrr::chuck(list_decay_settings, "min_separation"),
        vec_separation_window = purrr::chuck(
          list_decay_settings,
          "loss_separation_window"
        )
      )
    )
  ) |>
  dplyr::select(
    "continent_id",
    "slice_set",
    "method",
    "data_decay_loss"
  ) |>
  tidyr::unnest(cols = "data_decay_loss") |>
  dplyr::left_join(
    dplyr::select(
      data_corrected_decay_summary,
      "continent_id",
      "slice_set",
      "method",
      "half_life",
      "half_life_lwr_95",
      "half_life_upr_95",
      flag_half_life_identifiable = "flag_identifiable"
    ),
    by = dplyr::join_by("continent_id", "slice_set", "method"),
    relationship = "one-to-one"
  )

data_corrected_decay_curve <-
  data_corrected_decay |>
  dplyr::select(
    "continent_id",
    "slice_set",
    "method",
    "data_decay_curve"
  ) |>
  tidyr::unnest(cols = "data_decay_curve")


#----------------------------------------------------------#
# 3. Sensitivity of the decay to the penalty form -----
#----------------------------------------------------------#

# Exploratory; the tables support the limits stated in the results note.
#   A pair is grouped by how many of its two slices are ridge slices.

# Similarity at comparable lags, with the ridge slices refitted with ridge
#   or without a penalty (both variants of the recovery analysis). The
#   group of a pair is that of the ridge variant in both.
vec_similarity_lag_range <-
  purrr::chuck(config_association_ceiling_analysis, "penalty_form_lag_range")

data_recovery_pairs <-
  resolve_latest_dated_file_path(
    file_name_base = "paleo_association_recovery_temporal_pairs",
    path_directory = here::here("Outputs/Tables"),
    file_extension = "csv"
  ) |>
  readr::read_csv(show_col_types = FALSE)

# The ridge variant of the recovery analysis must hold the pairs of the
#   main slice set; otherwise it was run on older records.
data_recovery_check <-
  data_pairs_corrected |>
  dplyr::filter(.data[["slice_set"]] == "all_fitted") |>
  dplyr::select("pair_id", "method", "similarity_corrected") |>
  dplyr::left_join(
    data_recovery_pairs |>
      dplyr::filter(.data[["slice_set"]] == "ridge") |>
      dplyr::select(
        "pair_id",
        "method",
        similarity_recovery = "similarity_corrected"
      ),
    by = dplyr::join_by("pair_id", "method"),
    relationship = "one-to-one"
  ) |>
  dplyr::mutate(
    flag_same = dplyr::near(
      .data[["similarity_corrected"]],
      .data[["similarity_recovery"]]
    )
  )

if (
  !base::all(dplyr::pull(data_recovery_check, "flag_same") %in% TRUE)
) {
  cli::cli_abort(
    c(
      "The pairs of the recovery analysis differ from the current pairs.",
      "i" = "Rerun {.file analyse_association_recovery.R} on the current
      records."
    )
  )
}

data_penalty_form_similarity <-
  data_recovery_pairs |>
  dplyr::filter(
    .data[["slice_set"]] %in% base::c("ridge", "no_penalty"),
    .data[["lag_years"]] >= vec_similarity_lag_range[[1L]],
    .data[["lag_years"]] <= vec_similarity_lag_range[[2L]]
  ) |>
  dplyr::select(-"covariance_penalty_class") |>
  dplyr::inner_join(
    data_recovery_pairs |>
      dplyr::filter(.data[["slice_set"]] == "ridge") |>
      dplyr::select("pair_id", "method", "covariance_penalty_class"),
    by = dplyr::join_by("pair_id", "method"),
    relationship = "many-to-one"
  ) |>
  dplyr::summarise(
    n_pairs = dplyr::n(),
    lag_mean = base::mean(.data[["lag_years"]]),
    n_shared_taxa_mean = base::mean(.data[["n_shared_taxa"]]),
    n_sites_min_mean = base::mean(.data[["n_sites_min"]]),
    similarity_mean = base::mean(.data[["similarity"]]),
    similarity_corrected_mean = base::mean(
      .data[["similarity_corrected"]]
    ),
    .by = base::c(
      "continent_id",
      "method",
      "covariance_penalty_class",
      "slice_set"
    )
  ) |>
  dplyr::rename(refit_variant = "slice_set") |>
  dplyr::mutate(
    lag_min = vec_similarity_lag_range[[1L]],
    lag_max = vec_similarity_lag_range[[2L]]
  ) |>
  dplyr::arrange(
    .data[["continent_id"]],
    .data[["method"]],
    .data[["covariance_penalty_class"]],
    .data[["refit_variant"]]
  )

# The sensitivity covariate model of synthesis component 06 (all lags;
#   lag, sites, shared taxa, turnover for union_zero, penalty class and
#   data coverage), fitted to the corrected similarities. The baseline of
#   the penalty class is the pair of two ridge slices.
vec_penalty_form_terms <-
  base::c("covariance_penalty_class", "flag_low_coverage_in_pair")

data_penalty_form_covariates <-
  data_pairs_corrected |>
  dplyr::filter(.data[["slice_set"]] == "all_fitted") |>
  dplyr::mutate(similarity = .data[["similarity_corrected"]]) |>
  tidyr::nest(data_pairs = -base::c("continent_id", "method")) |>
  dplyr::mutate(
    data_covariates = purrr::map2(
      .x = .data[["data_pairs"]],
      .y = .data[["method"]],
      .f = ~ {
        data_bootstrap <-
          compute_association_bootstrap(
            data_pairs = .x,
            fit_function = fit_association_covariate_model,
            n_bootstrap = purrr::chuck(list_decay_settings, "n_bootstrap"),
            seed = purrr::chuck(list_decay_settings, "seed"),
            flag_turnover_share = .y == "union_zero",
            vec_extra_terms = vec_penalty_form_terms,
            min_separation = 0
          ) |>
          dplyr::filter(.data[["term_status"]] == "estimated") |>
          dplyr::summarise(
            n_bootstrap_estimated = dplyr::n(),
            lwr_95_bootstrap = stats::quantile(
              x = .data[["estimate"]],
              probs = 0.025,
              names = FALSE
            ),
            upr_95_bootstrap = stats::quantile(
              x = .data[["estimate"]],
              probs = 0.975,
              names = FALSE
            ),
            .by = "term"
          )

        fit_association_covariate_model(
          data_pairs = .x,
          flag_turnover_share = .y == "union_zero",
          vec_extra_terms = vec_penalty_form_terms,
          min_separation = 0
        ) |>
          dplyr::select("term", "estimate", "r_squared", "n_pairs") |>
          dplyr::left_join(
            data_bootstrap,
            by = dplyr::join_by("term"),
            relationship = "one-to-one"
          )
      }
    )
  ) |>
  dplyr::select("continent_id", "method", "data_covariates") |>
  tidyr::unnest(cols = "data_covariates") |>
  dplyr::mutate(similarity_scale = "ceiling_corrected", .after = "method")

# The corrected decay of all fitted slices for two other sets of pairs:
#   without the pairs of one ridge slice and one slice without a penalty,
#   and with the ridge slices refitted without a penalty.
data_penalty_form_decay <-
  dplyr::bind_rows(
    without_mixed_pairs = data_pairs_corrected |>
      dplyr::filter(
        .data[["slice_set"]] == "all_fitted",
        .data[["covariance_penalty_class"]] != "mixed"
      ),
    no_penalty_refits = data_recovery_pairs |>
      dplyr::filter(
        .data[["slice_set"]] == "no_penalty",
        .data[["flag_comparable"]]
      ) |>
      dplyr::rename(separation = "lag_years"),
    .id = "pair_set"
  ) |>
  dplyr::mutate(similarity = .data[["similarity_corrected"]]) |>
  tidyr::nest(
    data_pairs = -base::c("continent_id", "pair_set", "method")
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
    data_decay_loss = purrr::pmap(
      .l = base::list(
        .data[["data_pairs"]],
        .data[["data_decay_fit"]],
        .data[["data_decay_bootstrap"]]
      ),
      .f = ~ compute_association_decay_loss(
        data_pairs = ..1,
        data_decay_fit = ..2,
        data_decay_bootstrap = ..3,
        min_separation = purrr::chuck(list_decay_settings, "min_separation"),
        vec_separation_window = purrr::chuck(
          list_decay_settings,
          "loss_separation_window"
        )
      ) |>
        dplyr::select(-"n_bootstrap", -"n_bootstrap_converged")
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
    )
  ) |>
  dplyr::select(
    "continent_id",
    "pair_set",
    "method",
    "data_decay_summary",
    "data_decay_loss"
  ) |>
  tidyr::unnest(cols = base::c("data_decay_summary", "data_decay_loss")) |>
  dplyr::mutate(
    similarity_scale = "ceiling_corrected",
    .after = "method"
  )


#----------------------------------------------------------#
# 4. Similarity at a fixed lag against age -----
#----------------------------------------------------------#

# Exploratory: whether change was faster in some periods. The similarity
#   follows the number of sites closely, so it is not read as speed until
#   the number of sites is controlled.
data_fixed_lag <-
  dplyr::bind_rows(
    published = data_pairs_corrected |>
      dplyr::filter(.data[["slice_set"]] == "all_fitted"),
    no_penalty = data_recovery_pairs |>
      dplyr::filter(
        .data[["slice_set"]] == "no_penalty",
        .data[["flag_comparable"]]
      ) |>
      dplyr::rename(separation = "lag_years"),
    .id = "model_variant"
  ) |>
  dplyr::filter(
    .data[["separation"]] ==
      purrr::chuck(config_association_ceiling_analysis, "fixed_lag_by_age")
  ) |>
  dplyr::mutate(age_mean = (.data[["age_1"]] + .data[["age_2"]]) / 2) |>
  dplyr::select(
    "continent_id",
    "method",
    "model_variant",
    "pair_id",
    "age_1",
    "age_2",
    "age_mean",
    "separation",
    "n_sites_1",
    "n_sites_2",
    "n_sites_min",
    "n_shared_taxa",
    "covariance_penalty_class",
    similarity_uncorrected = "similarity",
    similarity = "similarity_corrected"
  ) |>
  dplyr::arrange(
    .data[["continent_id"]],
    .data[["method"]],
    .data[["model_variant"]],
    .data[["age_mean"]]
  )

data_fixed_lag_correlation <-
  data_fixed_lag |>
  dplyr::summarise(
    n_pairs = dplyr::n(),
    correlation_sites = stats::cor(
      x = .data[["similarity"]],
      y = .data[["n_sites_min"]],
      method = "spearman"
    ),
    correlation_shared_taxa = stats::cor(
      x = .data[["similarity"]],
      y = .data[["n_shared_taxa"]],
      method = "spearman"
    ),
    .by = base::c("continent_id", "method", "model_variant", "separation")
  )


#----------------------------------------------------------#
# 5. Save the tables -----
#----------------------------------------------------------#

list_output_tables <-
  base::list(
    paleo_association_ceiling_summary = purrr::chuck(
      list_store_tables,
      "ceiling_summary"
    ),
    paleo_association_ceiling_summary_pooled = purrr::chuck(
      list_store_tables,
      "ceiling_summary_pooled"
    ),
    paleo_association_ceiling_matrix_size = purrr::chuck(
      list_store_tables,
      "matrix_size"
    ),
    paleo_association_ceiling_subset_similarity = purrr::chuck(
      list_store_tables,
      "subset_similarity"
    ),
    paleo_association_ceiling_replicate_pairs = data_replicate_pairs_typed,
    paleo_association_ceiling_replicate_records = data_replicate_records,
    paleo_association_ceiling_corrected_pairs = data_pairs_corrected,
    paleo_association_ceiling_corrected_decay_summary =
      data_decay_comparison,
    paleo_association_ceiling_corrected_decay_curve =
      data_corrected_decay_curve,
    paleo_association_ceiling_corrected_decay_loss =
      data_corrected_decay_loss,
    paleo_association_fixed_lag_by_age = data_fixed_lag,
    paleo_association_fixed_lag_correlation = data_fixed_lag_correlation,
    paleo_association_penalty_form_similarity = data_penalty_form_similarity,
    paleo_association_penalty_form_covariates = data_penalty_form_covariates,
    paleo_association_penalty_form_decay = data_penalty_form_decay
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
# 6. Figures -----
#----------------------------------------------------------#

vec_band_thresholds <-
  base::c(
    purrr::chuck(
      config_association_ceiling, "decision_rule", "threshold_noise"
    ),
    purrr::chuck(
      config_association_ceiling, "decision_rule", "threshold_sound"
    )
  )

# Labels in the reader's terms, shared with synthesis component 08.
vec_method_labels <-
  base::c(
    shared = "Shared taxa",
    union_zero = "All taxa, absent = 0"
  )

vec_continent_labels <-
  base::c(europe = "Europe", america = "North America")

vec_palette_penalty <-
  build_manuscript_palette(domain = "covariance_penalty")

# One label per refitted model; the factor order lists the temporal
#   slices by continent and age, then the spatial units from local to
#   continental, from the top of the figure down.
data_model_labels <-
  purrr::chuck(list_store_tables, "ceiling_summary") |>
  dplyr::distinct(
    .data[["source_model_id"]],
    .data[["model_family"]],
    .data[["continent_id"]],
    .data[["tier"]],
    .data[["age"]],
    .data[["covariance_penalty"]]
  ) |>
  dplyr::mutate(
    continent_label = base::unname(
      vec_continent_labels[.data[["continent_id"]]]
    ),
    tier_order = base::match(
      .data[["tier"]],
      base::c("local", "regional", "continental")
    ),
    unit_label = stringr::str_remove(
      .data[["source_model_id"]],
      "^spatial_[a-z]+_"
    ),
    model_label = dplyr::case_when(
      .data[["model_family"]] == "paleo_temporal" ~ stringr::str_glue(
        "{continent_label} {age / 1000} cal ka BP"
      ),
      .data[["tier"]] == "continental" ~ stringr::str_glue(
        "Continental {continent_label}"
      ),
      .default = stringr::str_glue(
        "{stringr::str_to_sentence(tier)} {unit_label}"
      )
    )
  ) |>
  dplyr::arrange(
    .data[["model_family"]] == "paleo_spatial",
    .data[["continent_id"]] != "europe",
    .data[["age"]],
    .data[["tier_order"]]
  ) |>
  dplyr::mutate(
    model_label = base::factor(
      .data[["model_label"]],
      levels = base::rev(.data[["model_label"]])
    )
  ) |>
  dplyr::select("source_model_id", "model_label", "covariance_penalty")

# Replicate similarity per model: every two converged seed replicates
#   (points), their median (bar), the refit with the production seed
#   against the production fit (cross), and the frozen band thresholds.
data_plot_replicates <-
  data_replicate_pairs_typed |>
  dplyr::filter(.data[["method"]] %in% base::c("union_zero", "shared")) |>
  dplyr::left_join(
    data_model_labels,
    by = dplyr::join_by("source_model_id"),
    relationship = "many-to-one"
  ) |>
  dplyr::mutate(
    flag_seed_pair = .data[["replicate_type_1"]] == "seed" &
      .data[["replicate_type_2"]] == "seed" &
      .data[["flag_converged_1"]] &
      .data[["flag_converged_2"]],
    flag_production_check = (.data[["replicate_type_1"]] == "production" &
      .data[["replicate_type_2"]] == "production_seed") |
      (.data[["replicate_type_1"]] == "production_seed" &
        .data[["replicate_type_2"]] == "production"),
    pair_type = dplyr::case_when(
      .data[["flag_seed_pair"]] ~ "seed_pair",
      .data[["flag_production_check"]] ~ "production_check",
      .default = NA_character_
    ),
    method = base::factor(
      .data[["method"]],
      levels = base::c("union_zero", "shared")
    ),
    # The penalised contrast of this store is the half-lasso of the
    #   production fits, not the ridge of the refits.
    covariance_penalty = dplyr::if_else(
      .data[["covariance_penalty"]] == "penalised",
      "half-lasso",
      "none"
    )
  ) |>
  dplyr::filter(!base::is.na(.data[["pair_type"]]))

plot_replicates <-
  plot_association_ceiling_replicates(
    data_replicate_pairs = data_plot_replicates,
    vec_band_thresholds = vec_band_thresholds,
    vec_penalty_colours = base::c(
      none = purrr::chuck(vec_palette_penalty, "both_unpenalised"),
      "half-lasso" = purrr::chuck(vec_palette_penalty, "both_penalised")
    ),
    vec_method_labels = vec_method_labels,
    jitter_seed = purrr::chuck(
      config_association_ceiling_analysis,
      "figure_jitter_seed"
    )
  )

# Uncorrected and ceiling-corrected similarity of the slice pairs against
#   lag, on the decision statistic, with the corrected decay curve; one
#   figure per slice set.
data_plot_decay_points <-
  data_pairs_corrected |>
  dplyr::filter(.data[["method"]] == statistic_decision) |>
  dplyr::select(
    "continent_id",
    "slice_set",
    "separation",
    uncorrected = "similarity",
    ceiling_corrected = "similarity_corrected"
  ) |>
  tidyr::pivot_longer(
    cols = base::c("uncorrected", "ceiling_corrected"),
    names_to = "similarity_scale",
    values_to = "similarity"
  ) |>
  dplyr::mutate(
    continent_id = base::factor(
      .data[["continent_id"]],
      levels = base::names(vec_continent_labels)
    )
  )

data_plot_decay_curve <-
  data_corrected_decay_curve |>
  dplyr::filter(.data[["method"]] == statistic_decision) |>
  dplyr::mutate(
    continent_id = base::factor(
      .data[["continent_id"]],
      levels = base::names(vec_continent_labels)
    )
  )

vec_slice_set_captions <-
  base::c(
    all_fitted = stringr::str_c(
      "All fitted slices: without a covariance penalty, or with a ridge ",
      "penalty. "
    ),
    unpenalised = "Slices without a covariance penalty only. "
  )

list_plots_corrected_decay <-
  vec_slice_sets |>
  rlang::set_names(
    stringr::str_glue("association_ceiling_corrected_decay_{vec_slice_sets}")
  ) |>
  purrr::map(
    .f = ~ {
      # Continents whose corrected decay is not identifiable are named in
      #   the caption, as in the decay figure of stage 05.
      vec_continents_unidentifiable <-
        data_corrected_decay_summary |>
        dplyr::filter(
          .data[["slice_set"]] == .x,
          .data[["method"]] == statistic_decision,
          !.data[["flag_identifiable"]]
        ) |>
        dplyr::pull("continent_id")

      text_unidentifiable <-
        if (
          base::length(vec_continents_unidentifiable) > 0L
        ) {
          stringr::str_c(
            " Not identifiable: ",
            stringr::str_c(
              vec_continent_labels[vec_continents_unidentifiable],
              collapse = ", "
            ),
            "."
          )
        } else {
          ""
        }

      plot_association_ceiling_corrected_decay(
        data_pairs = dplyr::filter(
          data_plot_decay_points,
          .data[["slice_set"]] == .x
        ),
        data_decay_curve = dplyr::filter(
          data_plot_decay_curve,
          .data[["slice_set"]] == .x
        ),
        vec_facet_labels = vec_continent_labels,
        separation_divisor = 1000,
        separation_label = "Lag between time slices (kyr)",
        similarity_label = stringr::str_glue(
          "Similarity, ",
          "{stringr::str_to_lower(vec_method_labels[[statistic_decision]])}"
        ),
        caption = stringr::str_wrap(
          string = stringr::str_c(
            purrr::chuck(vec_slice_set_captions, .x),
            "Curve and band: decay fitted to the ceiling-corrected ",
            "similarity (95 % bootstrap interval). Not corrected for ",
            "shared sites.",
            text_unidentifiable
          ),
          width = 130
        )
      )
    }
  )

# The shared-taxa statistic, as in the decay figure of stage 05.
plot_fixed_lag <-
  plot_association_similarity_by_age(
    data_pairs = dplyr::filter(
      data_fixed_lag,
      .data[["method"]] == "shared"
    ),
    vec_variant_labels = base::c(
      published = "As published (ridge penalty where chosen)",
      no_penalty = "No covariance penalty in any slice"
    ),
    vec_facet_labels = vec_continent_labels,
    caption = stringr::str_wrap(
      string = stringr::str_c(
        "Similarity, corrected for the ceiling, of time slices ",
        purrr::chuck(config_association_ceiling_analysis, "fixed_lag_by_age") /
          1000,
        " kyr apart (shared taxa), and number of sites in the smaller ",
        "slice. Not corrected for shared sites. Exploratory: similarity ",
        "follows the number of sites closely, so low values are not ",
        "evidence of faster change."
      ),
      width = 120
    )
  )

vec_figure_files <-
  base::c(
    base::list(
      association_ceiling_replicates = plot_replicates,
      association_fixed_lag_by_age = plot_fixed_lag
    ),
    list_plots_corrected_decay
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
# 7. Report -----
#----------------------------------------------------------#

cli::cli_inform(
  c(
    "v" = "Saved {base::length(vec_table_files)} tables and
    {base::length(vec_figure_files)} figure files.",
    "i" = "Tables: {path_output_tables}",
    "i" = "Figures: {path_output_figures}"
  )
)

print(
  purrr::chuck(list_store_tables, "ceiling_summary_pooled"),
  n = Inf,
  width = Inf
)

print(
  dplyr::select(
    data_decay_comparison,
    "continent_id",
    "slice_set",
    "method",
    "similarity_scale",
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
