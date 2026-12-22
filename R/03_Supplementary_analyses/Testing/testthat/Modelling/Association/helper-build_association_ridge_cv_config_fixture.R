# The design block of the ridge check, with the European 14 cal ka BP
#   slice as the control
build_association_ridge_cv_config_fixture <- function() {
  res <-
    base::list(
      selection = base::list(
        resolution_id = "genus",
        min_n_taxa = 10L,
        regularization_source = "unit_cv",
        model_families = base::c("paleo_temporal", "paleo_spatial")
      ),
      ridge_candidate = base::list(
        candidate_id = "candidate_ridge",
        alpha_cov = 1
      ),
      control_record_ids = "paleo_temporal__europe__genus__timeslice_14000",
      cv_config_target_names = base::list(
        paleo_temporal = "config_sjsdm_cv_fitting",
        paleo_spatial = "config_sjsdm_cv_fitting_genus"
      )
    )

  return(res)
}
