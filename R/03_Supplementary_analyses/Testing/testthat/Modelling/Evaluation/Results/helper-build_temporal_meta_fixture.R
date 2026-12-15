# Target metadata of a temporal store with slices 0 and 500: slice 500
#   has a built model chain, slice 0 a failed provenance and model
build_temporal_meta_fixture <- function() {
  res <-
    tibble::tibble(
      name = base::c(
        "data_sample_ids_timeslice_0",
        "data_sample_ids_timeslice_500",
        "data_sjsdm_cv_model_provenance_timeslice_500",
        "mod_jsdm_selected_timeslice_500",
        "list_jsdm_variance_partition_timeslice_500",
        "data_sjsdm_cv_model_provenance_timeslice_0",
        "mod_jsdm_selected_timeslice_0"
      ),
      error = base::c(
        NA_character_,
        NA_character_,
        NA_character_,
        NA_character_,
        NA_character_,
        "failed",
        "failed"
      ),
      time = base::as.POSIXct(
        base::c(
          "2026-11-01 10:00:00",
          "2026-11-01 10:00:00",
          "2026-11-02 10:00:00",
          "2026-11-03 10:00:00",
          "2026-11-04 10:00:00",
          "2026-11-02 10:00:00",
          "2026-11-03 10:00:00"
        ),
        tz = "UTC"
      )
    )

  return(res)
}
