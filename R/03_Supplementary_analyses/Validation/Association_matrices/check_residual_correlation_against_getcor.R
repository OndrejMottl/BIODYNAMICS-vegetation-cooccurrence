#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#   Check the stored residual correlations against getCor()
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# The association records compute the residual correlation of each fitted
#   sjSDM model from its stored sigma, as cov2cor(sigma sigma^T + I),
#   instead of calling sjSDM::getCor(), which rebuilds the torch model in
#   Python. This script confirms, for every fitted record of the latest
#   association-record artefact, that the stored matrix equals the matrix
#   sjSDM::getCor() returns, up to a tolerance of 1e-5 (single-precision
#   rounding of the Python back end is about 1e-7). A record whose matrix
#   dimensions differ, or whose difference is not a number, also fails.
# A record with the penalty form "ridge" is compared with its ridge refit:
#   the target of the ridge store keeps the fitted model inside the
#   variance partition of the refit.
# Inputs: the latest data_association_matrix_records in Outputs/Data and
#   the model stores it names (read-only). The metadata checksum of each
#   store is compared before and after; any change is fatal.
# Output (Documentation/Reports/Model_evaluation/
#   association_matrices_2026-12/):
#   - residual_correlation_getcor_check.csv: one row per fitted record
#     with the number of taxa and the largest absolute difference between
#     the stored matrix and sjSDM::getCor().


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

base::dir.create(
  path = path_output,
  showWarnings = FALSE,
  recursive = TRUE
)

tolerance_getcor <- 1e-5


#----------------------------------------------------------#
# 1. Load the fitted records -----
#----------------------------------------------------------#

data_association_matrix_records <-
  RUtilpol::get_latest_file(
    file_name = "data_association_matrix_records",
    dir = here::here("Outputs/Data")
  )

data_records_fitted <-
  data_association_matrix_records |>
  dplyr::filter(.data[["record_status"]] == "fitted") |>
  dplyr::mutate(
    store_path_absolute = here::here(.data[["model_store_path"]])
  )

vec_store_paths <-
  data_records_fitted |>
  dplyr::pull("store_path_absolute") |>
  base::unique()

data_checksums_before <-
  compute_store_metadata_checksums(vec_store_paths = vec_store_paths)

cli::cli_inform(
  c(
    "i" = "Comparing {base::nrow(data_records_fitted)} fitted records from
    {base::length(vec_store_paths)} stores with sjSDM::getCor()."
  )
)


#----------------------------------------------------------#
# 2. Compare with getCor() -----
#----------------------------------------------------------#

data_getcor_check <-
  data_records_fitted |>
  dplyr::select(
    "record_id",
    "model_family",
    "model_target_name",
    "store_path_absolute",
    "mat_residual_correlation",
    "penalty_form"
  ) |>
  purrr::pmap(
    .f = ~ {
      target_model <-
        targets::tar_read_raw(name = ..3, store = ..4)

      mod_sjsdm <-
        if (
          ..6 == "ridge"
        ) {
          purrr::chuck(
            target_model,
            "list_variance_partition",
            1L,
            "object"
          )
        } else {
          target_model
        }

      mat_getcor <-
        sjSDM::getCor(mod_sjsdm) |>
        base::unname()

      mat_stored <-
        base::unname(..5)

      flag_same_dimensions <-
        base::identical(
          base::dim(mat_getcor),
          base::dim(mat_stored)
        )

      # The difference exists only for matrices of equal dimensions;
      #   otherwise it stays NA and the record is reported below.
      max_abs_difference <- NA_real_

      if (
        base::isTRUE(flag_same_dimensions)
      ) {
        max_abs_difference <-
          base::max(base::abs(mat_getcor - mat_stored))
      }

      tibble::tibble(
        record_id = ..1,
        model_family = ..2,
        penalty_form = ..6,
        n_taxa = base::nrow(mat_stored),
        flag_same_dimensions = flag_same_dimensions,
        max_abs_difference = max_abs_difference
      )
    }
  ) |>
  purrr::list_rbind()


#----------------------------------------------------------#
# 3. Confirm the stores were not changed and save -----
#----------------------------------------------------------#

data_checksums_after <-
  compute_store_metadata_checksums(vec_store_paths = vec_store_paths)

if (
  !base::identical(data_checksums_before, data_checksums_after)
) {
  cli::cli_abort("Target metadata changed while the stores were read.")
}

readr::write_csv(
  x = data_getcor_check,
  file = base::file.path(path_output, "residual_correlation_getcor_check.csv")
)

data_getcor_failed <-
  data_getcor_check |>
  dplyr::filter(
    !.data[["flag_same_dimensions"]] |
      base::is.na(.data[["max_abs_difference"]]) |
      .data[["max_abs_difference"]] > .env[["tolerance_getcor"]]
  )

if (
  base::nrow(data_getcor_failed) > 0L
) {
  cli::cli_abort(
    c(
      "Stored correlations differ from sjSDM::getCor().",
      "x" = "Records: {dplyr::pull(data_getcor_failed, 'record_id')}."
    )
  )
}

cli::cli_inform(
  c(
    "v" = "All {base::nrow(data_getcor_check)} fitted records equal
    sjSDM::getCor() (largest difference
    {base::format(base::max(data_getcor_check[['max_abs_difference']]),
    digits = 2)}); store metadata unchanged."
  )
)
