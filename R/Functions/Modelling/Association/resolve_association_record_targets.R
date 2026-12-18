#' @title Resolve the Store Targets of Association Records
#' @description
#' Applies the target-naming rules of the fossil and modern pipelines to
#' give, for each expected model, the names of its model, model-input,
#' sample-ID and regularisation-selection targets.
#' @param model_family
#' Character vector. Each element is `"paleo_temporal"`, `"paleo_spatial"`
#' or `"modern_spatial"`.
#' @param resolution_id
#' Character vector of taxonomic resolutions (for example `"genus"`,
#' `"family"`, `"functional_type"` or `"ft_modern"`), the same length as
#' `model_family`. Used for the spatial families only.
#' @param age
#' Numeric vector of slice ages in years BP, the same length as
#' `model_family`. Must be a whole number for temporal records; ignored
#' (may be `NA`) for spatial records.
#' @param model_source
#' Character vector, the same length as `model_family`. `"main"` for the
#' main fitting route, `"low_coverage"` for a temporal slice fitted by the
#' low-coverage route, or `"none"` for a temporal slice without a model.
#' Spatial records must be `"main"`.
#' @param target_naming
#' A single character string. `"current"` (default) for the current
#' pipelines; `"june_archive"` for the temporal stores archived from the
#' June 2026 fits, whose model targets start with `model_` and which have
#' no regularisation-selection target.
#' @return
#' A tibble with one row per input element and the character columns
#' `model_target_name`, `input_target_name`, `sample_ids_target_name` and
#' `regularization_target_name`. All four are `NA` when `model_source` is
#' `"none"`; `regularization_target_name` is `NA` under `"june_archive"`.
#' @details
#' Spatial stores name targets by resolution
#' (`mod_jsdm_selected_<resolution>`); temporal stores by slice
#' (`mod_jsdm_selected_timeslice_<age>`, or
#' `mod_low_coverage_jsdm_selected_timeslice_<age>` for the low-coverage
#' route, whose regularisation is in
#' `data_low_coverage_regularization_selection_timeslice_<age>`).
#' @examples
#' resolve_association_record_targets(
#'   model_family = c("paleo_spatial", "paleo_temporal"),
#'   resolution_id = c("genus", "genus"),
#'   age = c(NA, 500),
#'   model_source = c("main", "low_coverage")
#' )
#' @export
resolve_association_record_targets <- function(
    model_family,
    resolution_id,
    age,
    model_source,
    target_naming = "current") {
  vec_model_families <-
    base::c("paleo_temporal", "paleo_spatial", "modern_spatial")

  assertthat::assert_that(
    base::is.character(model_family) &&
      base::length(model_family) > 0L &&
      base::all(model_family %in% vec_model_families),
    msg = stringr::str_c(
      "`model_family` must be a non-empty character vector of ",
      "paleo_temporal, paleo_spatial or modern_spatial."
    )
  )

  n_records <-
    base::length(model_family)

  assertthat::assert_that(
    base::is.character(resolution_id) &&
      base::length(resolution_id) == n_records,
    msg = stringr::str_c(
      "`resolution_id` must be a character vector as long as ",
      "`model_family`."
    )
  )

  assertthat::assert_that(
    base::is.numeric(age) &&
      base::length(age) == n_records,
    msg = "`age` must be a numeric vector as long as `model_family`."
  )

  assertthat::assert_that(
    base::is.character(model_source) &&
      base::length(model_source) == n_records &&
      base::all(model_source %in% base::c("main", "low_coverage", "none")),
    msg = stringr::str_c(
      "`model_source` must be a character vector as long as ",
      "`model_family` of main, low_coverage or none."
    )
  )

  assertthat::assert_that(
    assertthat::is.string(target_naming) &&
      target_naming %in% base::c("current", "june_archive"),
    msg = "`target_naming` must be 'current' or 'june_archive'."
  )

  vec_is_temporal <-
    model_family == "paleo_temporal"

  assertthat::assert_that(
    base::all(model_source[!vec_is_temporal] == "main"),
    msg = "Spatial records must have `model_source` 'main'."
  )

  assertthat::assert_that(
    base::all(
      !base::is.na(resolution_id[!vec_is_temporal]) &
        base::nzchar(resolution_id[!vec_is_temporal])
    ),
    msg = "Spatial records need a non-empty `resolution_id`."
  )

  vec_is_temporal_model <-
    vec_is_temporal & model_source != "none"

  assertthat::assert_that(
    base::all(
      !base::is.na(age[vec_is_temporal_model]) &
        age[vec_is_temporal_model] >= 0 &
        age[vec_is_temporal_model] ==
          base::round(age[vec_is_temporal_model])
    ),
    msg = "Temporal records need a whole, non-negative `age`."
  )

  if (
    target_naming == "june_archive"
  ) {
    assertthat::assert_that(
      base::all(vec_is_temporal) &&
        base::all(model_source %in% base::c("main", "none")),
      msg = stringr::str_c(
        "`target_naming` 'june_archive' applies to main-route ",
        "paleo_temporal records only."
      )
    )
  }

  # Ages are printed as integers so that 500 never becomes "5e+02".
  vec_suffix <-
    dplyr::if_else(
      condition = vec_is_temporal,
      true = stringr::str_c(
        "timeslice_",
        base::format(
          x = base::round(dplyr::coalesce(age, 0)),
          scientific = FALSE,
          trim = TRUE
        )
      ),
      false = resolution_id
    )

  vec_model_prefix <-
    dplyr::case_when(
      target_naming == "june_archive" ~ "model_jsdm_selected_",
      model_source == "low_coverage" ~ "mod_low_coverage_jsdm_selected_",
      .default = "mod_jsdm_selected_"
    )

  vec_regularization_prefix <-
    dplyr::case_when(
      target_naming == "june_archive" ~ NA_character_,
      model_source == "low_coverage" ~
        "data_low_coverage_regularization_selection_",
      .default = "data_sjsdm_regularization_selection_for_fit_"
    )

  vec_has_model <-
    model_source != "none"

  res <-
    tibble::tibble(
      model_target_name = dplyr::if_else(
        condition = vec_has_model,
        true = stringr::str_c(vec_model_prefix, vec_suffix),
        false = NA_character_
      ),
      input_target_name = dplyr::if_else(
        condition = vec_has_model,
        true = stringr::str_c("data_model_input_", vec_suffix),
        false = NA_character_
      ),
      sample_ids_target_name = dplyr::if_else(
        condition = vec_has_model,
        true = stringr::str_c("data_sample_ids_", vec_suffix),
        false = NA_character_
      ),
      regularization_target_name = dplyr::if_else(
        condition = vec_has_model,
        true = stringr::str_c(vec_regularization_prefix, vec_suffix),
        false = NA_character_
      )
    )

  return(res)
}
