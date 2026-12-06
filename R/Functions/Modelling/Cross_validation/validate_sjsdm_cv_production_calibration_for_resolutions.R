#' @title Validate Production Calibration for the Fitted Resolutions
#' @description
#' Stage 03 fitting check of the calibration evidence and the published CV
#' fit budgets, limited to the resolutions a fitting run uses.
#' @param profile_id
#' Main spatial (`project_<analysis>_<tier>`) or paleo temporal
#' (`project_paleo_temporal_<continent>`) configuration profile.
#' @param resolution_ids
#' Optional character vector of resolutions to check. `NULL` (default) uses
#' [resolve_paleo_spatial_resolution_ids()] for fossil spatial profiles,
#' `genus` for temporal profiles, and all three resolutions for modern
#' spatial profiles.
#' @param path_report
#' Folder holding `calibration_representatives.csv` and
#' `assigned_production_budgets.csv`; also passed to
#' `validate_budgets_function`.
#' @param validate_calibration_function
#' Injectable evidence check with the arguments and behaviour of
#' [validate_sjsdm_cv_production_calibration()].
#' @param validate_budgets_function
#' Injectable budget check with the arguments and behaviour of
#' [validate_sjsdm_cv_published_budgets()].
#' @return
#' Invisibly, `NULL` when the evidence and the published budgets are valid.
#' @details
#' Spatial profiles check the representatives of their analysis and tier at
#' the requested resolutions, so a genus and family fit does not require
#' functional-type evidence. A temporal profile checks the representative
#' its published budget came from (`cv_budget_source_scale_id` in
#' `assigned_production_budgets.csv`), so temporal Asia, which cannot be
#' calibrated, is checked through the representative whose budget it
#' inherited. No matching representative is an error. Pass this function as
#' `validate_calibration_function` to [run_sjsdm_tuning_sequence()].
#' @seealso [validate_sjsdm_cv_production_calibration()],
#' [validate_sjsdm_cv_published_budgets()]
#' @examples
#' \dontrun{
#' validate_sjsdm_cv_production_calibration_for_resolutions(
#'   profile_id = "project_paleo_spatial_regional",
#'   resolution_ids = c("genus", "family")
#' )
#' }
#' @export
validate_sjsdm_cv_production_calibration_for_resolutions <- function(
    profile_id,
    resolution_ids = NULL,
    path_report = here::here(
      "Documentation", "Reports", "Model_calibration", "sjsdm_cv_fit_budget"
    ),
    validate_calibration_function = validate_sjsdm_cv_production_calibration,
    validate_budgets_function = validate_sjsdm_cv_published_budgets) {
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
  assertthat::assert_that(
    base::is.function(validate_calibration_function),
    base::is.function(validate_budgets_function),
    msg = "The calibration and budget checks must be functions."
  )
  flag_temporal <-
    stringr::str_detect(
      string = profile_id,
      pattern = "^project_paleo_temporal_"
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
  vec_allowed_resolution_ids <-
    if (
      flag_temporal
    ) {
      "genus"
    } else {
      base::c("genus", "family", "functional_type")
    }
  vec_resolution_ids <-
    if (
      !base::is.null(resolution_ids)
    ) {
      resolution_ids
    } else if (
      analysis_id == "paleo_spatial"
    ) {
      resolve_paleo_spatial_resolution_ids()
    } else {
      vec_allowed_resolution_ids
    }
  assertthat::assert_that(
    base::is.character(vec_resolution_ids),
    base::length(vec_resolution_ids) > 0L,
    base::all(vec_resolution_ids %in% vec_allowed_resolution_ids),
    !base::anyDuplicated(vec_resolution_ids),
    msg = stringr::str_c(
      "resolution_ids must be distinct values of ",
      stringr::str_c(vec_allowed_resolution_ids, collapse = ", "),
      " for this profile."
    )
  )
  file_representatives <-
    base::file.path(path_report, "calibration_representatives.csv")
  assertthat::assert_that(
    base::file.exists(file_representatives),
    msg = stringr::str_c(
      "No calibration representatives are registered. First run stage 02: ",
      "R/02_Main_analyses/02_Model_calibration/01_run_model_calibration.R"
    )
  )

  data_profile_representatives <-
    readr::read_csv(
      file = file_representatives,
      show_col_types = FALSE
    ) |>
    dplyr::filter(
      .data[["analysis_id"]] == .env[["analysis_id"]],
      .data[["tier_id"]] == .env[["tier_id"]],
      .data[["resolution_id"]] %in% vec_resolution_ids
    )

  # A temporal profile needs only the representative whose accepted budget
  #   it was published with; Asia inherits a budget it cannot calibrate.
  data_required <-
    if (
      flag_temporal
    ) {
      file_assigned <-
        base::file.path(path_report, "assigned_production_budgets.csv")
      assertthat::assert_that(
        base::file.exists(file_assigned),
        msg = stringr::str_c(
          "No published CV budgets were found. First run stage 02: ",
          "R/02_Main_analyses/02_Model_calibration/",
          "01_run_model_calibration.R"
        )
      )
      vec_source_scale_ids <-
        readr::read_csv(
          file = file_assigned,
          col_types = readr::cols(.default = readr::col_character()),
          progress = FALSE
        ) |>
        dplyr::filter(
          .data[["analysis_id"]] == "paleo_temporal",
          .data[["scale_id"]] ==
            stringr::str_remove(
              string = profile_id,
              pattern = "^project_paleo_temporal_"
            )
        ) |>
        dplyr::pull("cv_budget_source_scale_id")
      data_profile_representatives |>
        dplyr::filter(.data[["scale_id"]] %in% vec_source_scale_ids)
    } else {
      data_profile_representatives
    }

  if (
    base::nrow(data_required) == 0L
  ) {
    cli::cli_abort(
      base::c(
        "No calibration representative matches {profile_id}.",
        "x" = "Resolutions: {.val {vec_resolution_ids}}.",
        "i" = stringr::str_c(
          "Run stage 02 for these groups: R/02_Main_analyses/",
          "02_Model_calibration/01_run_model_calibration.R"
        ),
        "i" = "No tuning or final-model fit was launched."
      )
    )
  }

  validate_calibration_function(
    profile_id = profile_id,
    data_representatives = data_required
  )
  validate_budgets_function(
    profile_id = profile_id,
    resolution_ids = vec_resolution_ids,
    path_report = path_report
  )

  return(base::invisible(NULL))
}
