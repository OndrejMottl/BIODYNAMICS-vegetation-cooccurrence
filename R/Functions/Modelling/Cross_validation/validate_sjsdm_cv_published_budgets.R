#' @title Validate Published CV Fit Budgets Against Accepted Evidence
#' @description
#' Recomputes the CV fit budgets of one production profile from its
#' accepted calibration evidence and stops when the published budgets
#' differ, so fitting cannot run with a budget the evidence did not accept.
#' @param profile_id
#' Main spatial (`project_<analysis>_<tier>`) or paleo temporal
#' (`project_paleo_temporal_<continent>`) configuration profile.
#' @param resolution_ids
#' Non-empty character vector of the resolutions to check. Temporal
#' profiles use `genus`.
#' @param path_report
#' Folder holding `calibration_unit_inventory.csv` and
#' `calibration_representatives.csv`.
#' @param path_evidence
#' Root of the calibration evidence, holding
#' `<profile_id>/<scale_id>/<resolution_id>/calibration_result.qs`.
#' @param path_model_tuning
#' Folder of the spatial tuning tables `model_tuning_<analysis>_<res>.csv`.
#' @param file_config
#' Generated configuration file that holds the temporal fit budgets.
#' @param load_evidence_function
#' Injectable reader of a saved calibration result.
#' @return
#' Invisibly, a tibble of the checked units with the recomputed and the
#' published `n_iter_initial`, `n_iter_max` and `n_sampling`.
#' @details
#' The units and representatives of the profile's analysis, tier and
#' resolutions are taken from the inventory, each representative's
#' `data_accepted_budget` is read from its evidence, and the assignment is
#' recomputed with [resolve_sjsdm_cv_calibration_budgets()]. Spatial
#' budgets are compared with every unit row of the tuning tables (`ft` names
#' the functional-type table). A temporal profile is compared with its own
#' `model_fitting.cross_validation.fit_budget` block in `file_config`; its
#' budget may come from another continent through the conservative
#' fallback. Any unit without a recomputed budget, without a published row,
#' or with a different value stops with the affected units. Evidence
#' compatibility itself is checked by
#' [validate_sjsdm_cv_production_calibration()].
#' @seealso [validate_sjsdm_cv_production_calibration_for_resolutions()]
#' @examples
#' \dontrun{
#' validate_sjsdm_cv_published_budgets(
#'   profile_id = "project_paleo_spatial_regional",
#'   resolution_ids = c("genus", "family")
#' )
#' }
#' @export
validate_sjsdm_cv_published_budgets <- function(
    profile_id,
    resolution_ids,
    path_report = here::here(
      "Documentation", "Reports", "Model_calibration", "sjsdm_cv_fit_budget"
    ),
    path_evidence = here::here("Data", "Temp", "Sjsdm_cv_calibration"),
    path_model_tuning = here::here("Data", "Input", "Model_tuning"),
    file_config = here::here("config.yml"),
    load_evidence_function = qs2::qs_read) {
  assertthat::assert_that(
    base::is.character(profile_id),
    base::length(profile_id) == 1L,
    !base::is.na(profile_id),
    stringr::str_detect(
      string = profile_id,
      pattern = stringr::str_c(
        "^project_((paleo|modern)_spatial_(continental|regional|local)|",
        "paleo_temporal_(europe|america|asia))$"
      )
    ),
    msg = "profile_id must be a main spatial or paleo temporal profile."
  )
  flag_temporal <-
    stringr::str_detect(
      string = profile_id,
      pattern = "^project_paleo_temporal_"
    )
  vec_allowed_resolution_ids <-
    if (
      flag_temporal
    ) {
      "genus"
    } else {
      base::c("genus", "family", "functional_type")
    }
  assertthat::assert_that(
    base::is.character(resolution_ids),
    base::length(resolution_ids) > 0L,
    base::all(resolution_ids %in% vec_allowed_resolution_ids),
    !base::anyDuplicated(resolution_ids),
    msg = stringr::str_c(
      "resolution_ids must be distinct values of ",
      stringr::str_c(vec_allowed_resolution_ids, collapse = ", "),
      " for this profile."
    )
  )
  file_inventory <-
    base::file.path(path_report, "calibration_unit_inventory.csv")
  file_representatives <-
    base::file.path(path_report, "calibration_representatives.csv")
  assertthat::assert_that(
    base::file.exists(file_inventory),
    base::file.exists(file_representatives),
    msg = stringr::str_c(
      "The calibration inventory is missing. First run stage 02: ",
      "R/02_Main_analyses/02_Model_calibration/01_run_model_calibration.R"
    )
  )
  assertthat::assert_that(
    base::is.function(load_evidence_function),
    msg = "load_evidence_function must be a function."
  )

  analysis_id <-
    if (
      flag_temporal
    ) {
      "paleo_temporal"
    } else {
      stringr::str_extract(
        string = profile_id,
        pattern = "(paleo|modern)_spatial"
      )
    }
  tier_id <-
    if (
      flag_temporal
    ) {
      "continental"
    } else {
      stringr::str_extract(
        string = profile_id,
        pattern = "[^_]+$"
      )
    }
  vec_unit_keys <-
    base::c(
      "analysis_id",
      "tier_id",
      "continent_id",
      "resolution_id",
      "scale_id"
    )
  config_text_columns <-
    readr::cols(.default = readr::col_character())

  data_units <-
    readr::read_csv(
      file = file_inventory,
      col_types = config_text_columns,
      progress = FALSE
    ) |>
    dplyr::filter(
      .data[["analysis_id"]] == .env[["analysis_id"]],
      .data[["tier_id"]] == .env[["tier_id"]],
      .data[["resolution_id"]] %in% resolution_ids
    ) |>
    dplyr::select(dplyr::all_of(vec_unit_keys))
  data_representatives <-
    readr::read_csv(
      file = file_representatives,
      col_types = config_text_columns,
      progress = FALSE
    ) |>
    dplyr::filter(
      .data[["analysis_id"]] == .env[["analysis_id"]],
      .data[["tier_id"]] == .env[["tier_id"]],
      .data[["resolution_id"]] %in% resolution_ids
    )
  if (
    base::nrow(data_representatives) == 0L
  ) {
    cli::cli_abort(
      base::c(
        "No calibration representative is registered for {profile_id}.",
        "i" = "Resolutions: {.val {resolution_ids}}. Rerun stage 02."
      )
    )
  }

  data_accepted <-
    data_representatives |>
    base::nrow() |>
    base::seq_len() |>
    purrr::map(
      .f = ~ {
        data_unit <-
          data_representatives[.x, , drop = FALSE]
        calibration_profile <-
          if (
            flag_temporal
          ) {
            stringr::str_c(
              "project_paleo_temporal_",
              data_unit[["continent_id"]][[1L]]
            )
          } else {
            profile_id
          }
        file_evidence <-
          base::file.path(
            path_evidence,
            calibration_profile,
            data_unit[["scale_id"]][[1L]],
            data_unit[["resolution_id"]][[1L]],
            "calibration_result.qs"
          )
        list_result <-
          base::tryCatch(
            expr = load_evidence_function(file = file_evidence),
            error = function(error_condition) {
              cli::cli_abort(
                base::c(
                  "Calibration evidence is unreadable.",
                  "x" = "File: {file_evidence}",
                  "i" = stringr::str_c(
                    "First run stage 02: R/02_Main_analyses/",
                    "02_Model_calibration/01_run_model_calibration.R"
                  )
                )
              )
            }
          )
        data_budget <-
          purrr::pluck(
            .x = list_result,
            "data_accepted_budget",
            .default = NULL
          )
        if (
          !base::is.data.frame(data_budget) ||
            base::nrow(data_budget) != 1L ||
            !base::all(
              base::c(
                "budget_order", "n_iter_initial", "n_iter_max", "n_sampling"
              ) %in% base::colnames(data_budget)
            )
        ) {
          cli::cli_abort(
            base::c(
              "Calibration evidence has no single accepted budget.",
              "x" = "File: {file_evidence}"
            )
          )
        }
        data_unit |>
          dplyr::select(dplyr::all_of(vec_unit_keys), "selection_reason") |>
          dplyr::mutate(
            budget_order = base::as.integer(data_budget[["budget_order"]]),
            n_iter_initial = base::as.integer(data_budget[["n_iter_initial"]]),
            n_iter_max = base::as.integer(data_budget[["n_iter_max"]]),
            n_sampling = base::as.integer(data_budget[["n_sampling"]])
          )
      }
    ) |>
    purrr::list_rbind()

  data_assigned_all <-
    resolve_sjsdm_cv_calibration_budgets(
      data_units = data_units,
      data_accepted = data_accepted
    )
  data_assigned <-
    if (
      flag_temporal
    ) {
      data_assigned_all |>
        dplyr::filter(
          .data[["scale_id"]] ==
            stringr::str_remove(
              string = profile_id,
              pattern = "^project_paleo_temporal_"
            )
        )
    } else {
      data_assigned_all
    }

  data_published <-
    if (
      flag_temporal
    ) {
      list_fit_budget <-
        load_config_value(
          config_id = profile_id,
          value = base::c("model_fitting", "cross_validation", "fit_budget"),
          file = file_config
        )
      tibble::tibble(
        resolution_id = "genus",
        scale_id = stringr::str_remove(
          string = profile_id,
          pattern = "^project_paleo_temporal_"
        ),
        published_n_iter_initial = base::as.integer(
          purrr::pluck(
            .x = list_fit_budget,
            "n_iter_initial",
            .default = NA
          )
        ),
        published_n_iter_max = base::as.integer(
          purrr::pluck(
            .x = list_fit_budget,
            "n_iter_max",
            .default = NA
          )
        ),
        published_n_sampling = base::as.integer(
          purrr::pluck(
            .x = list_fit_budget,
            "n_sampling",
            .default = NA
          )
        )
      )
    } else {
      resolution_ids |>
        purrr::map(
          .f = ~ {
            file_tuning <-
              base::file.path(
                path_model_tuning,
                stringr::str_c(
                  "model_tuning_",
                  analysis_id,
                  "_",
                  dplyr::if_else(.x == "functional_type", "ft", .x),
                  ".csv"
                )
              )
            assertthat::assert_that(
              base::file.exists(file_tuning),
              msg = stringr::str_c("Missing tuning table: ", file_tuning)
            )
            readr::read_csv(
              file = file_tuning,
              col_types = readr::cols(
                .default = readr::col_character(),
                cv_n_iter_initial = readr::col_integer(),
                cv_n_iter_max = readr::col_integer(),
                cv_n_sampling = readr::col_integer()
              ),
              progress = FALSE
            ) |>
              dplyr::mutate(resolution_id = .x) |>
              dplyr::select(
                "resolution_id",
                "scale_id",
                published_n_iter_initial = "cv_n_iter_initial",
                published_n_iter_max = "cv_n_iter_max",
                published_n_sampling = "cv_n_sampling"
              )
          }
        ) |>
        purrr::list_rbind()
    }

  res <-
    data_assigned |>
    dplyr::left_join(
      data_published,
      by = dplyr::join_by(resolution_id, scale_id),
      relationship = "many-to-one"
    ) |>
    dplyr::mutate(
      n_iter_initial = base::as.integer(.data[["cv_n_iter_initial"]]),
      n_iter_max = base::as.integer(.data[["cv_n_iter_max"]]),
      n_sampling = base::as.integer(.data[["cv_n_sampling"]]),
      flag_matching = dplyr::coalesce(
        .data[["cv_budget_status"]] == "calibrated" &
          .data[["n_iter_initial"]] == .data[["published_n_iter_initial"]] &
          .data[["n_iter_max"]] == .data[["published_n_iter_max"]] &
          .data[["n_sampling"]] == .data[["published_n_sampling"]],
        FALSE
      )
    ) |>
    dplyr::select(
      dplyr::all_of(vec_unit_keys),
      "cv_budget_source_scale_id",
      "n_iter_initial",
      "n_iter_max",
      "n_sampling",
      "published_n_iter_initial",
      "published_n_iter_max",
      "published_n_sampling",
      "flag_matching"
    )

  data_mismatched <-
    res |>
    dplyr::filter(!.data[["flag_matching"]])
  if (
    base::nrow(data_mismatched) > 0L
  ) {
    vec_mismatches <-
      stringr::str_glue(
        "{data_mismatched[['resolution_id']]}/",
        "{data_mismatched[['scale_id']]}: evidence ",
        "{data_mismatched[['n_iter_initial']]}/",
        "{data_mismatched[['n_iter_max']]}/",
        "{data_mismatched[['n_sampling']]}, published ",
        "{data_mismatched[['published_n_iter_initial']]}/",
        "{data_mismatched[['published_n_iter_max']]}/",
        "{data_mismatched[['published_n_sampling']]}"
      )
    cli::cli_abort(
      base::c(
        "Published CV fit budgets differ from the accepted evidence.",
        "x" = "Profile: {profile_id}",
        stats::setNames(
          object = base::as.character(
            utils::head(
              x = vec_mismatches,
              n = 20L
            )
          ),
          nm = base::rep(
            x = "x",
            times = base::min(20L, base::length(vec_mismatches))
          )
        ),
        "i" = stringr::str_c(
          "Republish with R/02_Main_analyses/02_Model_calibration/",
          "01_run_model_calibration.R. No tuning or fit was launched."
        )
      )
    )
  }

  return(base::invisible(res))
}
