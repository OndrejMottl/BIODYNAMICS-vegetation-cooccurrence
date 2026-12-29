#' @title Load the Number of Sites of the Tuned Units
#' @description
#' Reads from the tuning artifact of every unit how many sites its
#' cross-validation used.
#' @param data_tuning_summary
#' Table from [load_sjsdm_tuning_summaries()] with `source_store`,
#' `resolution_id` and `source_id`.
#' @param target_prefix
#' Name of the tuning artifact without the resolution suffix.
#' @param read_target_function
#' Function that reads one target. Injected in tests.
#' @return
#' Tibble with `source_store`, `resolution_id`, `source_id` and `n_sites`.
#' @seealso [build_sjsdm_ladder_tier_artifacts()]
#' @export
load_sjsdm_tuning_unit_sites <- function(
  data_tuning_summary,
  target_prefix = "list_sjsdm_cv_tuning_artifact",
  read_target_function = targets::tar_read_raw
) {
  vec_unit_columns <-
    base::c("source_store", "resolution_id", "source_id")

  assertthat::assert_that(
    base::is.data.frame(data_tuning_summary) &&
      base::all(
        vec_unit_columns %in% base::colnames(data_tuning_summary)
      ),
    msg = "`data_tuning_summary` must identify the unit of every row."
  )

  assertthat::assert_that(
    assertthat::is.string(target_prefix),
    base::is.function(read_target_function),
    msg = "The target prefix or the reader is invalid."
  )

  data_units <-
    data_tuning_summary |>
    dplyr::distinct(dplyr::pick(dplyr::all_of(vec_unit_columns)))

  vec_sites <-
    base::seq_len(base::nrow(data_units)) |>
    purrr::map_int(
      .f = ~ {
        list_artifact <-
          read_target_function(
            name = stringr::str_c(
              target_prefix,
              data_units[["resolution_id"]][[.x]],
              sep = "_"
            ),
            store = data_units[["source_store"]][[.x]]
          )

        data_fold_metrics <-
          purrr::chuck(
            list_artifact,
            "payload",
            "data_candidate_fold_metrics"
          )

        # Every fold divides all sites of the unit into two parts
        vec_fold_sites <-
          data_fold_metrics[["n_train_locations"]] +
          data_fold_metrics[["n_test_locations"]]

        base::as.integer(base::max(vec_fold_sites))
      }
    )

  res <-
    data_units |>
    dplyr::mutate(n_sites = vec_sites)

  return(res)
}
