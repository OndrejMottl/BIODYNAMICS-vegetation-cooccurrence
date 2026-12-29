testthat::test_that("the number of sites comes from the folds", {
  data_sites <-
    load_sjsdm_tuning_unit_sites(
      data_tuning_summary = tibble::tibble(
        source_store = "store",
        resolution_id = c("timeslice_0", "timeslice_0", "timeslice_500"),
        source_id = c("timeslice_0", "timeslice_0", "timeslice_500")
      ),
      read_target_function = function(name, store) {
        list(
          payload = list(
            data_candidate_fold_metrics = tibble::tibble(
              n_train_locations = if (
                name == "list_sjsdm_cv_tuning_artifact_timeslice_0"
              ) {
                c(40L, 41L)
              } else {
                c(400L, 401L)
              },
              n_test_locations = c(11L, 10L)
            )
          )
        )
      }
    )

  testthat::expect_equal(data_sites$n_sites, c(51L, 411L))
})
