#' @title Validate the Penalty Labels of Association Ceiling Models
#' @description
#' Checks that the covariance-penalty label each refitted model carries
#' from the configuration agrees with the covariance penalty its
#' production model actually selected. The label decides which slices
#' enter the paper-level ceiling verdict, so a mislabel stops the
#' analysis.
#' @param data_records
#' A data frame with one row per record and the columns
#' `source_model_id`, `covariance_penalty` (`"penalised"` or
#' `"unpenalised"`) and `lambda_cov` (the selected covariance penalty).
#' @return
#' `data_records`, invisibly, when every label agrees. Aborts otherwise,
#' naming the models whose label does not agree.
#' @details
#' A model is penalised when its `lambda_cov` is above 0 and unpenalised
#' when it is 0. A missing `lambda_cov` agrees with neither label.
#' @seealso [build_association_replicate_design()],
#'   [build_association_replicate_record()]
#' @examples
#' \dontrun{
#' validate_association_ceiling_penalty_labels(
#'   data_records = data_replicate_records
#' )
#' }
#' @export
validate_association_ceiling_penalty_labels <- function(data_records) {
  vec_required_columns <-
    base::c("source_model_id", "covariance_penalty", "lambda_cov")

  assertthat::assert_that(
    base::is.data.frame(data_records) &&
      base::all(vec_required_columns %in% base::names(data_records)),
    msg = stringr::str_c(
      "`data_records` must be a data frame with the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::all(
      dplyr::pull(data_records, "covariance_penalty") %in%
        base::c("penalised", "unpenalised")
    ),
    msg = stringr::str_c(
      "`covariance_penalty` must be \"penalised\" or \"unpenalised\"."
    )
  )

  vec_models_mislabelled <-
    data_records |>
    dplyr::mutate(
      flag_label_agrees = dplyr::case_when(
        base::is.na(.data[["lambda_cov"]]) ~ FALSE,
        .data[["covariance_penalty"]] == "penalised" ~
          .data[["lambda_cov"]] > 0,
        .default = .data[["lambda_cov"]] == 0
      )
    ) |>
    dplyr::filter(!.data[["flag_label_agrees"]]) |>
    dplyr::pull("source_model_id") |>
    base::unique()

  if (
    base::length(vec_models_mislabelled) > 0L
  ) {
    cli::cli_abort(
      c(
        "The covariance-penalty label of
        {base::length(vec_models_mislabelled)} model{?s} does not agree
        with the selected `lambda_cov`.",
        "x" = "{vec_models_mislabelled}"
      )
    )
  }

  res <- data_records

  return(base::invisible(res))
}
