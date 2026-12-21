#' @title Load the Records of the Production Models Being Replicated
#' @description
#' Reads the selected production model of every source model in a
#' replicate design from its own store and returns one record per model,
#' in the same form as the replicate records.
#' @param data_design
#' A data frame from [build_association_replicate_design()] with at least
#' `source_model_id`, `store_path`, `target_suffix`,
#' `selection_target_name` and `model_target_name`; the other columns
#' of the first row of each source model are carried into its record.
#' @param max_linear_trend_slope,max_median_diff
#' Convergence thresholds passed to [build_association_replicate_record()].
#' Defaults `0.01` and `1`.
#' @param read_target_fn
#' Function with the arguments `name` and `store` that reads one target.
#' Default [targets::tar_read_raw()]; injected in tests.
#' @return
#' A tibble with one row per source model, built by
#' [build_association_replicate_record()], with `record_id` and
#' `replicate_id` `<source_model_id>__production`, `replicate_type`
#' `"production"`, `seed` the seed stored in the model (`NA` when absent),
#' no subset, and `fit_seconds` `NA`.
#' @details
#' The function reads the model named by `model_target_name`, the
#' selection named by `selection_target_name` and
#' `data_sample_ids_<suffix>`, and never writes to the store. A missing
#' target aborts through `read_target_fn`.
#' @seealso [fit_association_replicate_model()]
#' @examples
#' \dontrun{
#' load_association_production_records(
#'   data_design = data_association_replicate_design
#' )
#' }
#' @export
load_association_production_records <- function(
  data_design,
  max_linear_trend_slope = 0.01,
  max_median_diff = 1,
  read_target_fn = targets::tar_read_raw
) {
  assertthat::assert_that(
    base::is.data.frame(data_design) &&
      base::nrow(data_design) > 0L &&
      base::all(
        base::c(
          "source_model_id",
          "store_path",
          "target_suffix",
          "selection_target_name",
          "model_target_name"
        ) %in%
          base::names(data_design)
      ),
    msg = stringr::str_c(
      "`data_design` must be a non-empty data frame with ",
      "`source_model_id`, `store_path`, `target_suffix`, ",
      "`selection_target_name` and `model_target_name`."
    )
  )

  assertthat::assert_that(
    base::is.function(read_target_fn),
    msg = "`read_target_fn` must be a function."
  )

  data_models <-
    data_design |>
    dplyr::distinct(.data[["source_model_id"]], .keep_all = TRUE)

  res <-
    data_models |>
    base::split(f = base::seq_len(base::nrow(data_models))) |>
    purrr::map(
      .f = ~ {
        path_store <-
          dplyr::pull(.x, "store_path")

        target_suffix <-
          dplyr::pull(.x, "target_suffix")

        mod_sjsdm <-
          read_target_fn(
            name = dplyr::pull(.x, "model_target_name"),
            store = path_store
          )

        data_design_row <-
          .x |>
          dplyr::mutate(
            replicate_id = stringr::str_c(
              .data[["source_model_id"]],
              "__production"
            ),
            replicate_type = "production",
            seed = base::as.integer(
              purrr::pluck(mod_sjsdm, "seed", .default = NA_integer_)
            ),
            dplyr::across(
              .cols = dplyr::any_of("subset_fraction"),
              .fns = ~ NA_real_
            ),
            dplyr::across(
              .cols = dplyr::any_of("subset_seed"),
              .fns = ~ NA_integer_
            )
          )

        build_association_replicate_record(
          mod_sjsdm = mod_sjsdm,
          data_design_row = data_design_row,
          data_selection = read_target_fn(
            name = dplyr::pull(.x, "selection_target_name"),
            store = path_store
          ),
          data_sample_ids = read_target_fn(
            name = stringr::str_c("data_sample_ids_", target_suffix),
            store = path_store
          ),
          max_linear_trend_slope = max_linear_trend_slope,
          max_median_diff = max_median_diff
        )
      }
    ) |>
    purrr::list_rbind()

  return(res)
}
