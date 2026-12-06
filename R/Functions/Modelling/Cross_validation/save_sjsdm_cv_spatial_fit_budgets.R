#' @title Save Calibrated CV Fit Budgets to Spatial Tuning Tables
#' @description
#' Writes the assigned CV fit budgets of the in-scope spatial calibration
#' groups into their `model_tuning_<analysis>_<resolution>.csv` tables. Only
#' the five `cv_n_*` columns change; every other column stays byte-identical
#' and tables of out-of-scope groups are not touched.
#' @param data_assigned
#' Assigned production budgets, as returned by
#' [resolve_sjsdm_cv_calibration_budgets()], with `analysis_id`,
#' `resolution_id`, `scale_id`, `cv_n_iter_initial`, `cv_n_iter_max`,
#' `cv_n_sampling`, `cv_n_step_size` and `cv_n_early_stopping`.
#' @param vec_group_ids
#' Non-empty character vector of known group IDs in scope. Temporal groups
#' are ignored here; their budgets are published to the temporal profiles.
#' @param path_model_tuning
#' Folder of the spatial tuning tables.
#' @param path_backup
#' Folder that receives an unchanged copy of every table before it is
#' replaced. Existing backups are never overwritten.
#' @return
#' A tibble with one row per updated table: `group_id`, `file_tuning`,
#' `file_backup` and `n_units`.
#' @details
#' The tables are named with `ft` for the `functional_type` resolution.
#' Tables are read with every column as character and no missing-value
#' conversion, so no column type is inferred; all-missing optimizer columns
#' broke an October 2026 publication when their type was guessed. The
#' assigned values are formatted as `readr::write_csv(na = "NA")` writes
#' them. Every scale of a table must receive exactly one budget with finite
#' iterations and sampling, and every budget must match a table row. Before
#' a table is replaced, all non-budget columns are checked to be identical
#' to the original; after writing, the table is read back with explicit
#' types and checked for parsing problems and for the published values.
#' @seealso [save_sjsdm_cv_calibration_group_rows()]
#' @examples
#' \dontrun{
#' save_sjsdm_cv_spatial_fit_budgets(
#'   data_assigned = data_assigned,
#'   vec_group_ids = c("paleo_spatial_genus", "paleo_spatial_family"),
#'   path_model_tuning = here::here("Data/Input/Model_tuning"),
#'   path_backup = tempfile()
#' )
#' }
#' @export
save_sjsdm_cv_spatial_fit_budgets <- function(
    data_assigned,
    vec_group_ids,
    path_model_tuning,
    path_backup) {
  vec_budget_columns <-
    base::c(
      "cv_n_iter_initial",
      "cv_n_iter_max",
      "cv_n_sampling",
      "cv_n_step_size",
      "cv_n_early_stopping"
    )

  assertthat::assert_that(
    base::is.data.frame(data_assigned),
    base::all(
      base::c(
        "analysis_id", "resolution_id", "scale_id", vec_budget_columns
      ) %in% base::colnames(data_assigned)
    ),
    msg = stringr::str_c(
      "data_assigned must hold analysis_id, resolution_id, scale_id and ",
      stringr::str_c(vec_budget_columns, collapse = ", "),
      "."
    )
  )
  assertthat::assert_that(
    base::is.character(path_model_tuning),
    base::length(path_model_tuning) == 1L,
    !base::is.na(path_model_tuning),
    base::dir.exists(path_model_tuning),
    msg = "path_model_tuning must be one existing folder."
  )
  assertthat::assert_that(
    base::is.character(path_backup),
    base::length(path_backup) == 1L,
    !base::is.na(path_backup),
    base::nzchar(path_backup),
    msg = "path_backup must be one non-empty path."
  )

  vec_known_group_ids <-
    resolve_sjsdm_cv_calibration_group_ids(group_ids_text = "")

  assertthat::assert_that(
    base::is.character(vec_group_ids),
    base::length(vec_group_ids) > 0L,
    base::all(vec_group_ids %in% vec_known_group_ids),
    msg = "vec_group_ids must hold at least one known calibration group."
  )

  config_text_columns <-
    readr::cols(.default = readr::col_character())
  config_published_columns <-
    readr::cols(
      .default = readr::col_character(),
      cv_n_iter_initial = readr::col_integer(),
      cv_n_iter_max = readr::col_integer(),
      cv_n_sampling = readr::col_integer(),
      cv_n_step_size = readr::col_double(),
      cv_n_early_stopping = readr::col_integer()
    )

  data_sources <-
    tibble::tibble(group_id = vec_known_group_ids) |>
    dplyr::filter(
      stringr::str_detect(
        string = .data[["group_id"]],
        pattern = "_spatial_"
      ),
      .data[["group_id"]] %in% vec_group_ids
    ) |>
    dplyr::mutate(
      analysis_id = stringr::str_extract(
        string = .data[["group_id"]],
        pattern = "^(paleo|modern)_spatial"
      ),
      resolution_id = stringr::str_remove(
        string = .data[["group_id"]],
        pattern = "^(paleo|modern)_spatial_"
      ),
      file_tuning = base::file.path(
        path_model_tuning,
        stringr::str_c(
          "model_tuning_",
          .data[["analysis_id"]],
          "_",
          dplyr::if_else(
            .data[["resolution_id"]] == "functional_type",
            "ft",
            .data[["resolution_id"]]
          ),
          ".csv"
        )
      ),
      file_backup = base::file.path(
        path_backup,
        base::basename(.data[["file_tuning"]])
      )
    )

  # Every table is checked and prepared before any file is written, so a
  #   failure leaves all tables unchanged.
  list_updates <-
    data_sources |>
    dplyr::select("group_id", "analysis_id", "resolution_id", "file_tuning") |>
    purrr::pmap(
      .f = ~ {
        analysis_id_source <- ..2
        resolution_id_source <- ..3
        file_tuning <- ..4
        assertthat::assert_that(
          base::file.exists(file_tuning),
          msg = stringr::str_c("Missing tuning table: ", file_tuning)
        )
        data_table_text <-
          readr::read_csv(
            file = file_tuning,
            col_types = config_text_columns,
            na = base::character(),
            trim_ws = FALSE,
            progress = FALSE
          )
        assertthat::assert_that(
          base::all(
            base::c("scale_id", vec_budget_columns) %in%
              base::colnames(data_table_text)
          ),
          msg = stringr::str_c(
            "The tuning table lacks scale_id or a cv_n_* column: ",
            file_tuning
          )
        )
        data_budget <-
          data_assigned |>
          dplyr::filter(
            .data[["analysis_id"]] == analysis_id_source,
            .data[["resolution_id"]] == resolution_id_source
          ) |>
          dplyr::select("scale_id", dplyr::all_of(vec_budget_columns))
        vec_table_scales <-
          data_table_text[["scale_id"]]
        vec_budget_scales <-
          data_budget[["scale_id"]]
        vec_missing_scales <-
          base::setdiff(vec_table_scales, vec_budget_scales)
        vec_extra_scales <-
          base::setdiff(vec_budget_scales, vec_table_scales)
        vec_unfinished_scales <-
          vec_budget_scales[
            !(
              base::is.finite(data_budget[["cv_n_iter_initial"]]) &
                base::is.finite(data_budget[["cv_n_iter_max"]]) &
                base::is.finite(data_budget[["cv_n_sampling"]])
            )
          ]
        if (
          base::anyDuplicated(vec_budget_scales) > 0L ||
            base::anyDuplicated(vec_table_scales) > 0L
        ) {
          cli::cli_abort(
            base::c(
              "Every scale of {.file {file_tuning}} needs exactly one budget.",
              "x" = "Repeated scales were found."
            )
          )
        }
        if (
          base::length(vec_missing_scales) > 0L ||
            base::length(vec_extra_scales) > 0L
        ) {
          cli::cli_abort(
            base::c(
              "Budgets and rows of {.file {file_tuning}} do not match.",
              "x" = "Scales without a budget: {.val {vec_missing_scales}}.",
              "x" = "Budgets without a row: {.val {vec_extra_scales}}."
            )
          )
        }
        if (
          base::length(vec_unfinished_scales) > 0L
        ) {
          cli::cli_abort(
            base::c(
              "Published budgets need finite iterations and sampling.",
              "x" = "Scales: {.val {vec_unfinished_scales}}."
            )
          )
        }

        file_budget_text <-
          base::tempfile(fileext = ".csv")
        readr::write_csv(
          x = data_budget,
          file = file_budget_text,
          na = "NA"
        )
        data_budget_text <-
          readr::read_csv(
            file = file_budget_text,
            col_types = config_text_columns,
            na = base::character(),
            trim_ws = FALSE,
            progress = FALSE
          )
        base::unlink(file_budget_text)

        data_updated_text <-
          dplyr::rows_update(
            x = data_table_text,
            y = data_budget_text,
            by = "scale_id"
          )
        assertthat::assert_that(
          base::identical(
            dplyr::select(
              data_table_text,
              -dplyr::all_of(vec_budget_columns)
            ),
            dplyr::select(
              data_updated_text,
              -dplyr::all_of(vec_budget_columns)
            )
          ),
          base::identical(
            base::colnames(data_table_text),
            base::colnames(data_updated_text)
          ),
          msg = stringr::str_c(
            "Only cv_n_* columns may change in ",
            file_tuning
          )
        )

        base::list(
          data_updated_text = data_updated_text,
          data_budget = data_budget
        )
      }
    )

  vec_existing_backups <-
    data_sources[["file_backup"]][
      base::file.exists(data_sources[["file_backup"]])
    ]
  if (
    base::length(vec_existing_backups) > 0L
  ) {
    cli::cli_abort(
      base::c(
        "A backup of a tuning table already exists and is never replaced.",
        "x" = "Existing backup: {.file {vec_existing_backups}}.",
        "i" = "Choose a new path_backup; no table was changed."
      )
    )
  }

  if (
    base::nrow(data_sources) > 0L
  ) {
    fs::dir_create(path_backup)
  }

  purrr::walk(
    .x = base::seq_len(base::nrow(data_sources)),
    .f = ~ {
      file_tuning <-
        data_sources[["file_tuning"]][[.x]]
      fs::file_copy(
        path = file_tuning,
        new_path = data_sources[["file_backup"]][[.x]],
        overwrite = FALSE
      )
      readr::write_csv(
        x = purrr::chuck(list_updates, .x, "data_updated_text"),
        file = file_tuning,
        na = "NA"
      )
      data_published <-
        readr::read_csv(
          file = file_tuning,
          col_types = config_published_columns,
          na = "NA",
          progress = FALSE
        )
      data_expected <-
        purrr::chuck(list_updates, .x, "data_budget") |>
        dplyr::mutate(
          dplyr::across(
            base::c("cv_n_iter_initial", "cv_n_iter_max", "cv_n_sampling"),
            base::as.integer
          )
        )
      data_compared <-
        data_published |>
        dplyr::select("scale_id", dplyr::all_of(vec_budget_columns)) |>
        dplyr::inner_join(
          data_expected,
          by = dplyr::join_by(scale_id),
          suffix = base::c("_published", "_expected")
        )
      if (
        base::nrow(readr::problems(data_published)) > 0L ||
          !base::identical(
            data_compared[["cv_n_iter_initial_published"]],
            data_compared[["cv_n_iter_initial_expected"]]
          ) ||
          !base::identical(
            data_compared[["cv_n_iter_max_published"]],
            data_compared[["cv_n_iter_max_expected"]]
          ) ||
          !base::identical(
            data_compared[["cv_n_sampling_published"]],
            data_compared[["cv_n_sampling_expected"]]
          )
      ) {
        cli::cli_abort(
          base::c(
            "The published tuning table does not read back as written.",
            "x" = "Table: {.file {file_tuning}}",
            "i" = "The original is in {.file {path_backup}}."
          )
        )
      }
    }
  )

  res <-
    data_sources |>
    dplyr::mutate(
      n_units = purrr::map_int(
        .x = list_updates,
        .f = ~ base::nrow(purrr::chuck(.x, "data_updated_text"))
      )
    ) |>
    dplyr::select("group_id", "file_tuning", "file_backup", "n_units")

  return(res)
}
