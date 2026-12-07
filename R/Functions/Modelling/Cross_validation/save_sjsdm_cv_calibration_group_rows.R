#' @title Save Calibration Rows for the Groups in Scope
#' @description
#' Merges the rows of the in-scope analysis x resolution groups into a
#' shared calibration CSV. Rows of in-scope groups are replaced; rows of
#' every other group stay byte-identical.
#' @param data_rows
#' Data frame of new rows with character columns `analysis_id` and
#' `resolution_id`. Every row must belong to a group in `vec_group_ids`.
#' @param file
#' Path of the CSV to update. It is created when missing.
#' @param vec_group_ids
#' Non-empty character vector of known group IDs in scope, as returned by
#' [resolve_sjsdm_cv_calibration_group_ids()].
#' @return
#' Invisibly, the saved table as a tibble of character columns, exactly as
#' it was written.
#' @details
#' The existing file is read with every column as character and no missing
#' value conversion, so out-of-scope rows are written back exactly as they
#' were read; no column type is inferred. New rows are formatted with
#' `readr::write_csv(na = "NA")`. They take the place of the first removed
#' in-scope row, or are appended when the file holds no in-scope row, so
#' out-of-scope rows keep their order. With every group in scope the file
#' equals `readr::write_csv(data_rows, file, na = "NA")`. A file whose
#' columns differ from `data_rows` is replaced only when it holds no
#' out-of-scope row; otherwise the merge is refused, because a schema change
#' needs an unscoped run.
#' @seealso [filter_sjsdm_cv_calibration_groups()]
#' @examples
#' \dontrun{
#' save_sjsdm_cv_calibration_group_rows(
#'   data_rows = data_inventory,
#'   file = "calibration_unit_inventory.csv",
#'   vec_group_ids = "paleo_spatial_genus"
#' )
#' }
#' @export
save_sjsdm_cv_calibration_group_rows <- function(
    data_rows,
    file,
    vec_group_ids) {
  assertthat::assert_that(
    base::is.data.frame(data_rows),
    base::all(
      base::c("analysis_id", "resolution_id") %in% base::colnames(data_rows)
    ),
    msg = "data_rows must be a data frame with analysis_id, resolution_id."
  )
  assertthat::assert_that(
    base::is.character(file),
    base::length(file) == 1L,
    !base::is.na(file),
    base::nzchar(file),
    msg = "file must be one non-empty path."
  )

  data_rows_in_scope <-
    filter_sjsdm_cv_calibration_groups(
      data_source = data_rows,
      vec_group_ids = vec_group_ids
    )

  assertthat::assert_that(
    base::nrow(data_rows_in_scope) == base::nrow(data_rows),
    msg = stringr::str_c(
      "data_rows holds rows outside the groups in scope: ",
      stringr::str_c(vec_group_ids, collapse = ", "),
      "."
    )
  )

  # Every column is read as text without missing-value conversion or
  #   whitespace trimming, so the rows written back are exactly the rows
  #   read; no type is inferred.
  config_text_columns <-
    readr::cols(.default = readr::col_character())

  file_new_rows <-
    base::tempfile(fileext = ".csv")
  readr::write_csv(
    x = data_rows,
    file = file_new_rows,
    na = "NA"
  )
  data_new_text <-
    readr::read_csv(
      file = file_new_rows,
      col_types = config_text_columns,
      na = base::character(),
      trim_ws = FALSE,
      progress = FALSE
    )
  base::unlink(file_new_rows)

  data_existing_text <-
    if (
      base::file.exists(file)
    ) {
      readr::read_csv(
        file = file,
        col_types = config_text_columns,
        na = base::character(),
        trim_ws = FALSE,
        progress = FALSE
      )
    } else {
      data_new_text[0L, ]
    }

  assertthat::assert_that(
    base::all(
      base::c("analysis_id", "resolution_id") %in%
        base::colnames(data_existing_text)
    ),
    msg = stringr::str_c(
      "The existing file has no analysis_id and resolution_id columns: ",
      file
    )
  )

  vec_existing_in_scope <-
    stringr::str_c(
      data_existing_text[["analysis_id"]],
      "_",
      data_existing_text[["resolution_id"]]
    ) %in% vec_group_ids
  data_kept_text <-
    data_existing_text[!vec_existing_in_scope, , drop = FALSE]

  if (
    !base::identical(
      base::colnames(data_existing_text),
      base::colnames(data_new_text)
    ) &&
      base::nrow(data_kept_text) > 0L
  ) {
    cli::cli_abort(
      base::c(
        "The file's columns differ from the new rows.",
        "x" = "File: {.file {file}}",
        "x" = "Its rows of other groups cannot be kept unchanged.",
        "i" = "Run stage 02 without BIODYNAMICS_CALIBRATION_GROUP_IDS."
      )
    )
  }

  # New rows take the place of the first replaced row, so the rows of other
  #   groups keep their order and the default run writes data_rows only.
  index_insert <-
    if (
      base::any(vec_existing_in_scope)
    ) {
      base::sum(!vec_existing_in_scope[
        base::seq_len(base::which(vec_existing_in_scope)[[1L]])
      ])
    } else {
      base::nrow(data_kept_text)
    }

  res <-
    if (
      base::nrow(data_kept_text) == 0L
    ) {
      data_new_text
    } else {
      dplyr::bind_rows(
        data_kept_text[base::seq_len(index_insert), , drop = FALSE],
        data_new_text,
        data_kept_text[
          base::setdiff(
            base::seq_len(base::nrow(data_kept_text)),
            base::seq_len(index_insert)
          ), ,
          drop = FALSE
        ]
      )
    }

  readr::write_csv(
    x = res,
    file = file,
    na = "NA"
  )

  return(base::invisible(res))
}
