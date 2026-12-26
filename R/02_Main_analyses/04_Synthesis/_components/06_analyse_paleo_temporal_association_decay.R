#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#      Analyse the decay of residual associations in time
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Compares the residual association matrices of every pair of fossil
#   temporal slices of a continent, in three similarity modes (union_zero,
#   shared and rarefied; the main figures of stage 05 use shared), tests each
#   pair against a label-permutation null, and fits the decay of the
#   similarity with lag (exponential plus floor, with intervals from a
#   bootstrap over slices) and a covariate regression.
# Every analysis is run on two slice sets: all fitted slices (the main
#   result), and only the slices without a covariance penalty
#   (lambda_cov = 0; the sensitivity analysis). In the association records
#   every slice with a covariance penalty is represented by its ridge
#   refit; a slice that kept the half-lasso fit of production would have a
#   nearly empty matrix and is left out. Pairs are labelled by their
#   penalty class, where "penalised" therefore means a ridge refit, and by
#   whether they include a low-coverage slice.
# The penalty form is tied to age (the ridge slices are mostly older than
#   12 cal ka BP), so pairs of mixed form have longer lags; the sensitivity
#   covariate model holds the penalty class for that reason.
# Workflow contract:
#   Run after 05_build_association_matrix_records.R. Reads only the latest
#   association records in Outputs/Data; opens no store. Writes dated CSV
#   tables to Outputs/Tables (pairs, comparability, decay summary,
#   covariate models, null by lag bin, decay curves). Uses parallel
#   workers for the permutation nulls and bootstrap fits; results do not
#   depend on the number of workers (the decay fits up to numerical
#   precision).


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

base::source(
  here::here("R/___setup_project___.R")
)

path_output_tables <-
  here::here("Outputs/Tables")

base::dir.create(
  path = path_output_tables,
  showWarnings = FALSE,
  recursive = TRUE
)

tag_date <-
  base::format(base::Sys.Date(), "%Y-%m-%d")

# Settings of the association-decay analysis (the June reproduction script
#   in R/03_Supplementary_analyses/Validation/Association_matrices keeps
#   its own copy on purpose, because it reproduces a fixed past analysis):
#   - a pair is compared only when the two slices share at least
#     min_shared_taxa taxa;
#   - the permutation null uses n_permutations label permutations, with the
#     seed of a pair being seed + its pair index;
#   - the rarefied mode uses n_rarefied_subsets subsets whose size is the
#     smallest shared-taxon count among the compared pairs;
#   - decay intervals come from n_bootstrap draws over slices, and the
#     decay is fitted on lags of at least min_separation years, because
#     adjacent slices share sites and interpolated samples;
#   - the main covariate model uses all compared pairs
#     (covariate_min_separation), as the June analysis did; a lag-restricted
#     version on lags of at least min_separation is reported beside it;
#   - a decay counts as identifiable when at least
#     min_share_bootstrap_converged of its bootstrap fits converge and its
#     fitted lags span at least min_half_lives_spanned half-lives;
#   - parallel work uses at most max_workers workers;
#   - exceedance is summarised in lag bins (vec_lag_breaks) and in the long
#     lag window vec_long_separation_range.
list_settings <-
  base::list(
    vec_methods = base::c("union_zero", "shared", "rarefied"),
    min_shared_taxa = 10L,
    n_permutations = 999L,
    n_rarefied_subsets = 100L,
    n_bootstrap = 999L,
    seed = 1234L,
    min_separation = 2000,
    covariate_min_separation = 0,
    min_share_bootstrap_converged = 0.9,
    min_half_lives_spanned = 2,
    vec_long_separation_range = base::c(13500, 20000),
    vec_lag_breaks = base::seq(from = 0, to = 20000, by = 1000),
    curve_step = 100,
    max_workers = 24L
  )

n_workers <-
  base::min(
    purrr::chuck(list_settings, "max_workers"),
    future::availableCores(omit = 2L)
  )


#----------------------------------------------------------#
# 1. Load the fitted temporal records -----
#----------------------------------------------------------#

data_association_matrix_records <-
  RUtilpol::get_latest_file(
    file_name = "data_association_matrix_records",
    dir = here::here("Outputs/Data")
  )

data_temporal_records <-
  data_association_matrix_records |>
  dplyr::filter(
    .data[["model_family"]] == "paleo_temporal",
    .data[["record_status"]] == "fitted",
    .data[["penalty_form"]] != "production_kept"
  )

if (
  base::nrow(data_temporal_records) == 0L
) {
  cli::cli_abort("The association records hold no fitted temporal slice.")
}


#----------------------------------------------------------#
# 2. Build the slice pairs -----
#----------------------------------------------------------#

data_temporal_pairs <-
  build_association_pair_table(
    data_records = data_temporal_records,
    vec_group_columns = "continent_id",
    separation_column = "age",
    min_shared_taxa = purrr::chuck(list_settings, "min_shared_taxa")
  )

# Which continents can be compared at all. A continent whose slices never
#   share enough taxa (Northern Asia holds at most 8 taxa per slice) gets no
#   decay curve.
data_temporal_comparability <-
  data_temporal_records |>
  dplyr::summarise(
    n_slices = dplyr::n(),
    n_slices_unpenalised = base::sum(.data[["penalty_form"]] == "none"),
    n_slices_ridge = base::sum(.data[["penalty_form"]] == "ridge"),
    n_taxa_max = base::max(.data[["n_taxa"]]),
    .by = "continent_id"
  ) |>
  dplyr::left_join(
    data_temporal_pairs |>
      dplyr::summarise(
        n_pairs = dplyr::n(),
        n_pairs_comparable = base::sum(.data[["flag_comparable"]]),
        n_shared_taxa_min = base::min(.data[["n_shared_taxa"]]),
        .by = "continent_id"
      ),
    by = dplyr::join_by(continent_id),
    relationship = "one-to-one"
  ) |>
  dplyr::mutate(
    comparability_status = dplyr::if_else(
      .data[["n_pairs_comparable"]] > 0L,
      "compared",
      "not_comparable_too_few_shared_taxa"
    )
  )

n_rarefied_taxa <-
  data_temporal_pairs |>
  dplyr::filter(.data[["flag_comparable"]]) |>
  dplyr::pull("n_shared_taxa") |>
  base::min()

cli::cli_inform(
  c(
    "i" = "{base::nrow(data_temporal_pairs)} slice pairs,
    {base::sum(dplyr::pull(data_temporal_pairs, 'flag_comparable'))}
    comparable; rarefied subsets of {n_rarefied_taxa} taxa."
  )
)


#----------------------------------------------------------#
# 3. Compute the similarities and their nulls -----
#----------------------------------------------------------#

future::plan(strategy = future::multisession, workers = n_workers)

data_temporal_similarity <-
  purrr::chuck(list_settings, "vec_methods") |>
  purrr::map(
    .f = ~ compute_association_pair_similarity(
      data_pairs = data_temporal_pairs,
      data_records = data_temporal_records,
      method = .x,
      min_shared_taxa = purrr::chuck(list_settings, "min_shared_taxa"),
      n_rarefied_taxa = n_rarefied_taxa,
      n_rarefied_subsets = purrr::chuck(list_settings, "n_rarefied_subsets"),
      n_permutations = purrr::chuck(list_settings, "n_permutations"),
      seed = purrr::chuck(list_settings, "seed")
    )
  ) |>
  purrr::list_rbind()

# The two slice sets: every fitted slice, and the slices without a
#   covariance penalty (a pair belongs to the second set when neither of
#   its slices has one).
data_temporal_similarity_sets <-
  dplyr::bind_rows(
    data_temporal_similarity |>
      dplyr::mutate(slice_set = "all_fitted"),
    data_temporal_similarity |>
      dplyr::filter(
        .data[["covariance_penalty_class"]] == "both_unpenalised"
      ) |>
      dplyr::mutate(slice_set = "unpenalised")
  ) |>
  dplyr::relocate("slice_set", "method", .after = "continent_id")


#----------------------------------------------------------#
# 4. Fit the decay and the covariate models -----
#----------------------------------------------------------#

data_temporal_groups <-
  data_temporal_similarity_sets |>
  dplyr::filter(.data[["flag_comparable"]]) |>
  tidyr::nest(
    data_pairs = -base::c("continent_id", "slice_set", "method")
  )

data_temporal_decay <-
  data_temporal_groups |>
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
        ),
        min_share_bootstrap_converged = purrr::chuck(
          list_settings,
          "min_share_bootstrap_converged"
        ),
        min_half_lives_spanned = purrr::chuck(
          list_settings,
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
          by = purrr::chuck(list_settings, "curve_step")
        )
      )
    )
  )

# The covariate model of the work package, with the turnover share for
#   union_zero, on all compared pairs ("main") and on the lags used by the
#   decay fit ("lag_restricted"); the sensitivity model adds the penalty
#   class and the low-coverage flag of the pair (left out where they are
#   constant). Intervals come from the same bootstrap over slices as the
#   decay.
data_covariate_specification <-
  tidyr::expand_grid(
    data_temporal_groups,
    covariate_model = base::c("main", "lag_restricted", "sensitivity")
  ) |>
  dplyr::filter(
    .data[["covariate_model"]] != "sensitivity" |
      .data[["slice_set"]] == "all_fitted"
  ) |>
  dplyr::mutate(
    covariate_min_separation = dplyr::if_else(
      condition = .data[["covariate_model"]] == "lag_restricted",
      true = purrr::chuck(list_settings, "min_separation"),
      false = purrr::chuck(list_settings, "covariate_min_separation")
    ),
    flag_turnover_share = .data[["method"]] == "union_zero",
    list_extra_terms = purrr::map(
      .x = .data[["covariate_model"]],
      .f = ~ if (
        .x == "sensitivity"
      ) {
        base::c("covariance_penalty_class", "flag_low_coverage_in_pair")
      } else {
        base::character()
      }
    )
  )

data_temporal_covariates <-
  data_covariate_specification |>
  dplyr::mutate(
    data_covariate_fit = purrr::pmap(
      .l = base::list(
        .data[["data_pairs"]],
        .data[["flag_turnover_share"]],
        .data[["list_extra_terms"]],
        .data[["covariate_min_separation"]]
      ),
      .f = ~ fit_association_covariate_model(
        data_pairs = ..1,
        flag_turnover_share = ..2,
        vec_extra_terms = ..3,
        min_separation = ..4
      )
    ),
    data_covariate_bootstrap = purrr::pmap(
      .l = base::list(
        .data[["data_pairs"]],
        .data[["flag_turnover_share"]],
        .data[["list_extra_terms"]],
        .data[["covariate_min_separation"]]
      ),
      .f = ~ compute_association_bootstrap(
        data_pairs = ..1,
        fit_function = fit_association_covariate_model,
        n_bootstrap = purrr::chuck(list_settings, "n_bootstrap"),
        seed = purrr::chuck(list_settings, "seed"),
        flag_turnover_share = ..2,
        vec_extra_terms = ..3,
        min_separation = ..4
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
    ),
    data_covariate_summary = purrr::map2(
      .x = .data[["data_covariate_fit"]],
      .y = .data[["data_covariate_bootstrap"]],
      .f = ~ .x |>
        dplyr::left_join(
          .y,
          by = dplyr::join_by(term),
          relationship = "one-to-one"
        )
    )
  )

future::plan(strategy = future::sequential)


#----------------------------------------------------------#
# 5. Build the plot-ready and summary tables -----
#----------------------------------------------------------#

data_temporal_decay_summary <-
  data_temporal_decay |>
  dplyr::select(
    "continent_id",
    "slice_set",
    "method",
    "data_decay_summary"
  ) |>
  tidyr::unnest("data_decay_summary") |>
  dplyr::mutate(
    min_separation = purrr::chuck(list_settings, "min_separation"),
    n_rarefied_taxa = n_rarefied_taxa,
    min_share_bootstrap_converged = purrr::chuck(
      list_settings,
      "min_share_bootstrap_converged"
    ),
    min_half_lives_spanned = purrr::chuck(
      list_settings,
      "min_half_lives_spanned"
    )
  ) |>
  dplyr::arrange(
    .data[["continent_id"]],
    .data[["slice_set"]],
    .data[["method"]]
  )

data_temporal_decay_curve <-
  data_temporal_decay |>
  dplyr::select("continent_id", "slice_set", "method", "data_decay_curve") |>
  tidyr::unnest("data_decay_curve")

# Pairs that share a slice are not independent, so only the bootstrap
#   intervals are reported; the OLS standard errors, intervals and p-values
#   are left out.
data_temporal_covariate_summary <-
  data_temporal_covariates |>
  dplyr::select(
    "continent_id",
    "slice_set",
    "method",
    "covariate_model",
    "covariate_min_separation",
    "data_covariate_summary"
  ) |>
  tidyr::unnest("data_covariate_summary") |>
  dplyr::select(-"std_error", -"p_value", -"lwr_95", -"upr_95")

data_temporal_null_by_lag <-
  data_temporal_similarity_sets |>
  dplyr::filter(.data[["flag_comparable"]]) |>
  summarise_association_null_by_separation(
    vec_separation_breaks = purrr::chuck(list_settings, "vec_lag_breaks"),
    vec_group_columns = base::c("continent_id", "slice_set", "method")
  )

data_temporal_pairs_output <-
  data_temporal_similarity_sets |>
  dplyr::rename(lag_years = "separation")


#----------------------------------------------------------#
# 6. Save the tables -----
#----------------------------------------------------------#

list_output_tables <-
  base::list(
    paleo_temporal_association_pairs = data_temporal_pairs_output,
    paleo_temporal_association_comparability = data_temporal_comparability,
    paleo_temporal_association_decay_summary = data_temporal_decay_summary,
    paleo_temporal_association_covariates = data_temporal_covariate_summary,
    paleo_temporal_association_null_by_lag = data_temporal_null_by_lag,
    paleo_temporal_association_decay_curve = data_temporal_decay_curve
  )

list_output_tables |>
  purrr::iwalk(
    .f = ~ readr::write_csv(
      x = .x,
      file = base::file.path(
        path_output_tables,
        stringr::str_glue("{.y}_{tag_date}.csv")
      )
    )
  )

cli::cli_inform(
  c(
    "v" = "Saved {base::length(list_output_tables)} association-decay
    tables for {base::nrow(data_temporal_decay_summary)} continent, slice
    set and mode combinations."
  )
)
