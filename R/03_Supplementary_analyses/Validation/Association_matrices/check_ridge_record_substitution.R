#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#   Check the ridge refits in the records and variance tables
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# The association records and the biotic shares use a ridge refit where
#   the half-lasso covariance penalty left the residual association matrix
#   nearly empty. This script confirms that the substitution changed those
#   models and nothing else:
#   - the number of records per model family and penalty form is as agreed;
#   - every record without a refit is identical to the pinned records of
#     19 December 2026, which hold the production fits only;
#   - every substituted record keeps its production inputs and holds the
#     matrix of its refit in the ridge store;
#   - in the spatial and temporal unit tables, every value of a model
#     without a refit equals the last tables built from production fits,
#     and the association share of every refit equals the share computed
#     here directly from its stored partition.
# Inputs (all read-only): the latest data_association_matrix_records in
#   Outputs/Data, the pinned file named by the profile
#   project_paleo_penalised_ridge, the ridge store, and the latest and the
#   earlier unit tables in Outputs/Tables.
# Output (Documentation/Reports/Model_evaluation/
#   association_matrices_2026-12/):
#   - ridge_record_substitution_check.csv: one row per check with the
#     number of values compared and the number that differ. The script
#     stops with an error when any differs.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

base::source(
  here::here("R/___setup_project___.R")
)

path_output <-
  here::here(
    "Documentation/Reports/Model_evaluation/association_matrices_2026-12"
  )

path_tables <-
  here::here("Outputs/Tables")

# The last tables built from production fits only.
file_spatial_production <-
  base::file.path(path_tables, "paleo_patterns_unit_2026-12-18.csv")

file_temporal_production <-
  base::file.path(
    path_tables,
    "paleo_temporal_patterns_unit_2026-12-17.csv"
  )

# The agreed numbers of fitted models.
data_expected_counts <-
  tibble::tribble(
    ~model_family, ~penalty_form, ~n_expected,
    "paleo_spatial", "none", 89L,
    "paleo_spatial", "production_kept", 5L,
    "paleo_spatial", "ridge", 63L,
    "paleo_temporal", "none", 51L,
    "paleo_temporal", "ridge", 43L
  )

# CSV files hold rounded values, so table values are compared with a
#   tolerance.
tolerance_table <- 1e-9


#----------------------------------------------------------#
# 1. Load the records, the refits and the tables -----
#----------------------------------------------------------#

list_config_ridge <-
  load_config_value(
    config_id = "project_paleo_penalised_ridge",
    value = "penalised_ridge"
  )

data_records_production <-
  qs2::qs_read(
    file = here::here(
      purrr::chuck(list_config_ridge, "source_records_file")
    )
  )

data_records <-
  RUtilpol::get_latest_file(
    file_name = "data_association_matrix_records",
    dir = here::here("Outputs/Data")
  )

data_refits <-
  load_association_ridge_refits(
    store_path = resolve_pipeline_store_path(
      pipeline_script = here::here(
        "R/Pipelines/pipeline_paleo_penalised_ridge.R"
      ),
      target_store = load_config_value(
        config_id = "project_paleo_penalised_ridge",
        value = "target_store"
      )
    ),
    vec_regularization_variants = "ridge"
  ) |>
  purrr::chuck("data_refits")

data_spatial_production <-
  readr::read_csv(file_spatial_production, show_col_types = FALSE)

data_temporal_production <-
  readr::read_csv(file_temporal_production, show_col_types = FALSE)

data_spatial <-
  resolve_latest_dated_file_path(
    file_name_base = "paleo_patterns_unit",
    path_directory = path_tables,
    file_extension = "csv"
  ) |>
  readr::read_csv(show_col_types = FALSE)

data_temporal <-
  resolve_latest_dated_file_path(
    file_name_base = "paleo_temporal_patterns_unit",
    path_directory = path_tables,
    file_extension = "csv"
  ) |>
  readr::read_csv(show_col_types = FALSE)


#----------------------------------------------------------#
# 2. Check the records -----
#----------------------------------------------------------#

data_counts_compared <-
  data_records |>
  dplyr::filter(.data[["record_status"]] == "fitted") |>
  dplyr::count(
    .data[["model_family"]],
    .data[["penalty_form"]],
    name = "n_records"
  ) |>
  dplyr::full_join(
    data_expected_counts,
    by = dplyr::join_by(model_family, penalty_form),
    relationship = "one-to-one"
  )

vec_ridge_ids <-
  data_records |>
  dplyr::filter(.data[["penalty_form"]] == "ridge") |>
  dplyr::pull("record_id")

vec_production_columns <-
  base::names(data_records_production)

# The columns that a substituted record takes from its refit.
vec_refit_columns <-
  base::c(
    "mat_residual_correlation",
    "alpha_cov",
    "candidate_id",
    "model_target_name",
    "model_target_hash",
    "model_built_at"
  )

flag_same_record_order <-
  base::identical(
    dplyr::pull(data_records, "record_id"),
    dplyr::pull(data_records_production, "record_id")
  )

vec_index_ridge <-
  base::which(dplyr::pull(data_records, "record_id") %in% vec_ridge_ids)

vec_index_other <-
  base::setdiff(base::seq_len(base::nrow(data_records)), vec_index_ridge)

vec_flag_other_same <-
  vec_production_columns |>
  purrr::map_lgl(
    .f = ~ base::identical(
      data_records[[.x]][vec_index_other],
      data_records_production[[.x]][vec_index_other]
    )
  )

vec_flag_ridge_inputs_same <-
  base::setdiff(vec_production_columns, vec_refit_columns) |>
  purrr::map_lgl(
    .f = ~ base::identical(
      data_records[[.x]][vec_index_ridge],
      data_records_production[[.x]][vec_index_ridge]
    )
  )

vec_flag_matrix_same <-
  vec_index_ridge |>
  purrr::map_lgl(
    .f = ~ {
      sel_record_id <-
        data_records[["record_id"]][[.x]]

      data_refit <-
        dplyr::filter(
          data_refits,
          .data[["source_model_id"]] == sel_record_id
        )

      base::identical(
        data_records[["mat_residual_correlation"]][[.x]],
        dplyr::pull(data_refit, "mat_residual_correlation")[[1L]]
      )
    }
  )


#----------------------------------------------------------#
# 3. Check the variance tables -----
#----------------------------------------------------------#

# Every numeric value of the two unit tables in long format, by model.
data_values <-
  base::list(
    spatial_new = data_spatial,
    spatial_production = data_spatial_production
  ) |>
  purrr::map(
    .f = ~ .x |>
      dplyr::mutate(
        record_id = stringr::str_c(
          "paleo_spatial",
          .data[["scale_id"]],
          .data[["resolution_id"]],
          sep = "__"
        )
      ) |>
      dplyr::select(
        "record_id",
        series = "component",
        dplyr::where(base::is.numeric)
      ) |>
      tidyr::pivot_longer(
        cols = -base::c("record_id", "series"),
        names_to = "measure",
        values_to = "value"
      )
  ) |>
  base::append(
    base::list(
      temporal_new = data_temporal,
      temporal_production = data_temporal_production
    ) |>
      purrr::map(
        .f = ~ .x |>
          dplyr::mutate(
            record_id = stringr::str_c(
              "paleo_temporal__",
              .data[["continent_id"]],
              "__genus__timeslice_",
              .data[["age"]]
            ),
            measure = .data[["result_type"]]
          ) |>
          dplyr::select("record_id", "series", "measure", "value")
      )
  )

data_values_compared <-
  dplyr::full_join(
    dplyr::bind_rows(
      purrr::chuck(data_values, "spatial_new"),
      purrr::chuck(data_values, "temporal_new")
    ),
    dplyr::bind_rows(
      purrr::chuck(data_values, "spatial_production"),
      purrr::chuck(data_values, "temporal_production")
    ),
    by = dplyr::join_by(record_id, series, measure),
    suffix = base::c("_new", "_production"),
    relationship = "one-to-one"
  ) |>
  dplyr::mutate(
    flag_same = dplyr::case_when(
      base::is.na(.data[["value_new"]]) |
        base::is.na(.data[["value_production"]]) ~
        base::is.na(.data[["value_new"]]) &
          base::is.na(.data[["value_production"]]),
      .default = base::abs(
        .data[["value_new"]] - .data[["value_production"]]
      ) <=
        tolerance_table
    )
  )

# Values that do not depend on the penalty: those of models without a
#   refit, and the network metrics, which come from the community data.
data_values_unchanged <-
  data_values_compared |>
  dplyr::filter(
    !.data[["record_id"]] %in% vec_ridge_ids |
      .data[["measure"]] == "network_metric"
  )

# The association share of each refit, directly from its partition: every
#   fraction that contains associations over the sum of all fractions,
#   negative fractions set to 0.
data_share_refit <-
  data_refits |>
  dplyr::filter(.data[["source_model_id"]] %in% vec_ridge_ids) |>
  dplyr::select("source_model_id", "list_variance_partition") |>
  purrr::pmap(
    .f = ~ {
      data_results <-
        purrr::chuck(..2, "results")

      vec_fraction <-
        base::pmax(data_results[["R2 Nagelkerke"]], 0)

      vec_name <-
        base::as.character(data_results[["models"]])

      flag_fraction <-
        stringr::str_starts(vec_name, "F_")

      flag_association <-
        flag_fraction & stringr::str_detect(vec_name, "_[AS]*B")

      tibble::tibble(
        record_id = ..1,
        share_refit = 100 *
          base::sum(vec_fraction[flag_association]) /
          base::sum(vec_fraction[flag_fraction])
      )
    }
  ) |>
  purrr::list_rbind()

data_share_compared <-
  data_values_compared |>
  dplyr::filter(
    .data[["record_id"]] %in% vec_ridge_ids,
    .data[["series"]] == "Associations",
    .data[["measure"]] %in%
      base::c(
        "R2_Nagelkerke_predictor_inclusive_percentage",
        "predictor_inclusive_variance_component"
      )
  ) |>
  dplyr::full_join(
    data_share_refit,
    by = dplyr::join_by(record_id),
    relationship = "one-to-one"
  ) |>
  dplyr::mutate(
    flag_same = dplyr::coalesce(
      base::abs(.data[["value_new"]] - .data[["share_refit"]]) <=
        tolerance_table,
      FALSE
    )
  )


#----------------------------------------------------------#
# 4. Report and save -----
#----------------------------------------------------------#

data_check <-
  tibble::tribble(
    ~check, ~n_compared, ~n_different,
    "records per model family and penalty form",
    base::nrow(data_counts_compared),
    base::sum(
      !purrr::map2_lgl(
        .x = data_counts_compared[["n_records"]],
        .y = data_counts_compared[["n_expected"]],
        .f = ~ base::isTRUE(.x == .y)
      )
    ),
    "record order",
    base::nrow(data_records),
    base::as.integer(!flag_same_record_order),
    "columns of the records without a refit",
    base::length(vec_flag_other_same),
    base::sum(!vec_flag_other_same),
    "production columns kept by the substituted records",
    base::length(vec_flag_ridge_inputs_same),
    base::sum(!vec_flag_ridge_inputs_same),
    "matrices of the substituted records against the ridge store",
    base::length(vec_flag_matrix_same),
    base::sum(!vec_flag_matrix_same),
    "table values that do not depend on the refits",
    base::nrow(data_values_unchanged),
    base::sum(!data_values_unchanged[["flag_same"]]),
    "association shares of the refits against their partitions",
    base::nrow(data_share_compared),
    base::sum(!data_share_compared[["flag_same"]])
  )

print(data_check, n = Inf, width = Inf)

readr::write_csv(
  x = data_check,
  file = base::file.path(path_output, "ridge_record_substitution_check.csv")
)

data_check_failed <-
  dplyr::filter(data_check, .data[["n_different"]] > 0L)

if (
  base::nrow(data_check_failed) > 0L
) {
  cli::cli_abort(
    c(
      "The substitution changed something other than intended.",
      "x" = "{dplyr::pull(data_check_failed, 'check')}"
    )
  )
}

cli::cli_inform(
  c(
    "v" = "The ridge refits replace {base::length(vec_ridge_ids)} records;
    nothing else changed."
  )
)
