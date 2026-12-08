testthat::test_that(
  "evaluate_sjsdm_cv_confirmation_switch() validates inputs",
  {
    data_benchmark <-
      tidyr::crossing(
        budget_order = 1:2,
        repeat_id = 1:2,
        fold_id = 1:5,
        candidate_id = base::c("candidate_001", "candidate_002")
      ) |>
      dplyr::mutate(
        converged = TRUE,
        normalized_loss = dplyr::if_else(
          .data[["candidate_id"]] == "candidate_002", 0.19, 0.2
        )
      )

    testthat::expect_error(
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = base::list(),
        budget_order = 2L,
        screening_candidate_id = "candidate_001"
      ),
      regexp = "Confirmation-switch inputs are incomplete"
    )
    testthat::expect_error(
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = dplyr::select(
          data_benchmark,
          -"converged"
        ),
        budget_order = 2L,
        screening_candidate_id = "candidate_001"
      ),
      regexp = "Confirmation-switch inputs are incomplete"
    )
    testthat::expect_error(
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_benchmark,
        budget_order = NA_integer_,
        screening_candidate_id = "candidate_001"
      ),
      regexp = "Confirmation-switch inputs are incomplete"
    )
    testthat::expect_error(
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_benchmark,
        budget_order = 1.5,
        screening_candidate_id = "candidate_001"
      ),
      regexp = "Confirmation-switch inputs are incomplete"
    )
    testthat::expect_error(
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_benchmark,
        budget_order = 2L,
        screening_candidate_id = ""
      ),
      regexp = "Confirmation-switch inputs are incomplete"
    )
    testthat::expect_error(
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_benchmark,
        budget_order = 2L,
        screening_candidate_id = "candidate_001",
        n_folds_expected = 0L
      ),
      regexp = "Confirmation-switch inputs are incomplete"
    )
    testthat::expect_error(
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_benchmark,
        budget_order = 2L,
        screening_candidate_id = "candidate_001",
        relative_loss_tolerance = -0.01
      ),
      regexp = "Confirmation-switch inputs are incomplete"
    )
  }
)

testthat::test_that(
  "evaluate_sjsdm_cv_confirmation_switch() returns one row",
  {
    data_benchmark <-
      tidyr::crossing(
        budget_order = 1:2,
        repeat_id = 1:2,
        fold_id = 1:5,
        candidate_id = base::c("candidate_001", "candidate_002")
      ) |>
      dplyr::mutate(
        converged = TRUE,
        normalized_loss = dplyr::if_else(
          .data[["candidate_id"]] == "candidate_002", 0.19, 0.2
        )
      )

    res <-
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_benchmark,
        budget_order = 2L,
        screening_candidate_id = "candidate_001"
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(base::nrow(res), 1L)
    testthat::expect_named(
      res,
      base::c(
        "confirmation_switch_candidate_id",
        "confirmation_switch_reference_budget_order",
        "confirmation_switch_loss_change_repeat_one",
        "confirmation_switch_loss_change_repeat_two",
        "confirmation_switch_loss_tolerance",
        "confirmation_switch_confirmed"
      )
    )
    testthat::expect_type(
      dplyr::pull(res, confirmation_switch_reference_budget_order),
      "integer"
    )
  }
)

testthat::test_that(
  "evaluate_sjsdm_cv_confirmation_switch() confirms a switch",
  {
    data_benchmark <-
      tidyr::crossing(
        budget_order = 1:2,
        repeat_id = 1:2,
        fold_id = 1:5,
        candidate_id = base::c("candidate_001", "candidate_002")
      ) |>
      dplyr::mutate(
        converged = TRUE,
        normalized_loss = dplyr::case_when(
          .data[["candidate_id"]] == "candidate_001" ~ 0.21,
          .data[["budget_order"]] == 1L & .data[["repeat_id"]] == 1L ~ 0.19,
          .data[["budget_order"]] == 1L ~ 0.2,
          .data[["repeat_id"]] == 1L ~ 0.191,
          .default = 0.202
        )
      )

    res <-
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_benchmark,
        budget_order = 2L,
        screening_candidate_id = "candidate_001",
        relative_loss_tolerance = 0.02
      )

    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_candidate_id),
      "candidate_002"
    )
    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_reference_budget_order),
      1L
    )
    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_loss_change_repeat_one),
      0.001 / 0.19,
      tolerance = 1e-8
    )
    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_loss_change_repeat_two),
      0.002 / 0.2,
      tolerance = 1e-8
    )
    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_loss_tolerance),
      0.02
    )
    testthat::expect_true(dplyr::pull(res, confirmation_switch_confirmed))
  }
)

testthat::test_that(
  "evaluate_sjsdm_cv_confirmation_switch() needs a reference",
  {
    data_benchmark <-
      tidyr::crossing(
        budget_order = 1L,
        repeat_id = 1:2,
        fold_id = 1:5,
        candidate_id = base::c("candidate_001", "candidate_002")
      ) |>
      dplyr::mutate(
        converged = TRUE,
        normalized_loss = dplyr::if_else(
          .data[["candidate_id"]] == "candidate_002", 0.19, 0.2
        )
      )

    res <-
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_benchmark,
        budget_order = 1L,
        screening_candidate_id = "candidate_001"
      )

    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_candidate_id),
      "candidate_002"
    )
    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_reference_budget_order),
      NA_integer_
    )
    testthat::expect_false(dplyr::pull(res, confirmation_switch_confirmed))
  }
)

testthat::test_that(
  "evaluate_sjsdm_cv_confirmation_switch() needs repeat agreement",
  {
    data_benchmark <-
      tidyr::crossing(
        budget_order = 1:2,
        repeat_id = 1:2,
        fold_id = 1:5,
        candidate_id = base::c("candidate_001", "candidate_002")
      ) |>
      dplyr::mutate(
        converged = TRUE,
        normalized_loss = dplyr::case_when(
          .data[["budget_order"]] == 2L & .data[["repeat_id"]] == 1L &
            .data[["candidate_id"]] == "candidate_002" ~ 0.25,
          .data[["candidate_id"]] == "candidate_002" ~ 0.19,
          .default = 0.2
        )
      )

    res <-
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_benchmark,
        budget_order = 2L,
        screening_candidate_id = "candidate_001"
      )

    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_candidate_id),
      NA_character_
    )
    testthat::expect_false(dplyr::pull(res, confirmation_switch_confirmed))
  }
)

testthat::test_that(
  "evaluate_sjsdm_cv_confirmation_switch() needs a reference winner",
  {
    data_benchmark <-
      tidyr::crossing(
        budget_order = 1:2,
        repeat_id = 1:2,
        fold_id = 1:5,
        candidate_id = base::c("candidate_001", "candidate_002")
      ) |>
      dplyr::mutate(
        converged = TRUE,
        normalized_loss = dplyr::case_when(
          .data[["candidate_id"]] == "candidate_002" ~ 0.19,
          .data[["budget_order"]] == 1L ~ 0.185,
          .default = 0.2
        )
      )

    res <-
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_benchmark,
        budget_order = 2L,
        screening_candidate_id = "candidate_001"
      )

    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_candidate_id),
      "candidate_002"
    )
    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_reference_budget_order),
      1L
    )
    testthat::expect_false(dplyr::pull(res, confirmation_switch_confirmed))
  }
)

testthat::test_that(
  "evaluate_sjsdm_cv_confirmation_switch() needs reference agreement",
  {
    data_benchmark <-
      tidyr::crossing(
        budget_order = 1:2,
        repeat_id = 1:2,
        fold_id = 1:5,
        candidate_id = base::c("candidate_001", "candidate_002")
      ) |>
      dplyr::mutate(
        converged = TRUE,
        normalized_loss = dplyr::case_when(
          .data[["candidate_id"]] == "candidate_002" ~ 0.19,
          .data[["budget_order"]] == 1L & .data[["repeat_id"]] == 2L ~ 0.185,
          .default = 0.2
        )
      )

    res <-
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_benchmark,
        budget_order = 2L,
        screening_candidate_id = "candidate_001"
      )

    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_candidate_id),
      "candidate_002"
    )
    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_reference_budget_order),
      1L
    )
    testthat::expect_false(dplyr::pull(res, confirmation_switch_confirmed))
  }
)

testthat::test_that(
  "evaluate_sjsdm_cv_confirmation_switch() needs another winner",
  {
    data_benchmark <-
      tidyr::crossing(
        budget_order = 1:2,
        repeat_id = 1:2,
        fold_id = 1:5,
        candidate_id = base::c("candidate_001", "candidate_002")
      ) |>
      dplyr::mutate(
        converged = TRUE,
        normalized_loss = dplyr::if_else(
          .data[["candidate_id"]] == "candidate_002", 0.19, 0.2
        )
      )

    res <-
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_benchmark,
        budget_order = 2L,
        screening_candidate_id = "candidate_002"
      )

    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_candidate_id),
      NA_character_
    )
    testthat::expect_false(dplyr::pull(res, confirmation_switch_confirmed))
  }
)

testthat::test_that(
  "evaluate_sjsdm_cv_confirmation_switch() checks each repeat",
  {
    data_benchmark <-
      tidyr::crossing(
        budget_order = 1:2,
        repeat_id = 1:2,
        fold_id = 1:5,
        candidate_id = base::c("candidate_001", "candidate_002")
      ) |>
      dplyr::mutate(
        converged = TRUE,
        normalized_loss = dplyr::case_when(
          .data[["candidate_id"]] == "candidate_001" ~ 0.3,
          .data[["budget_order"]] == 2L & .data[["repeat_id"]] == 2L ~ 0.21,
          .default = 0.2
        )
      )

    res <-
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_benchmark,
        budget_order = 2L,
        screening_candidate_id = "candidate_001",
        relative_loss_tolerance = 0.02
      )

    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_loss_change_repeat_one),
      0
    )
    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_loss_change_repeat_two),
      0.05,
      tolerance = 1e-8
    )
    testthat::expect_false(dplyr::pull(res, confirmation_switch_confirmed))
  }
)

testthat::test_that(
  "evaluate_sjsdm_cv_confirmation_switch() skips to a reference",
  {
    data_benchmark <-
      dplyr::bind_rows(
        tidyr::crossing(
          budget_order = base::c(1L, 5L),
          repeat_id = 1:2,
          fold_id = 1:5,
          candidate_id = base::c("candidate_001", "candidate_002")
        ),
        tidyr::crossing(
          budget_order = 3L,
          repeat_id = 1:2,
          fold_id = 1:5,
          candidate_id = base::c("candidate_001", "candidate_003")
        )
      ) |>
      dplyr::mutate(
        converged = TRUE,
        normalized_loss = dplyr::case_when(
          .data[["candidate_id"]] == "candidate_002" ~ 0.19,
          .data[["candidate_id"]] == "candidate_003" ~ 0.1,
          .default = 0.2
        )
      )

    res <-
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_benchmark,
        budget_order = 5L,
        screening_candidate_id = "candidate_001"
      )

    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_reference_budget_order),
      1L
    )
    testthat::expect_true(dplyr::pull(res, confirmation_switch_confirmed))
  }
)

testthat::test_that(
  "evaluate_sjsdm_cv_confirmation_switch() stops at reference",
  {
    data_benchmark <-
      tidyr::crossing(
        budget_order = 1:3,
        repeat_id = 1:2,
        fold_id = 1:5,
        candidate_id = base::c("candidate_001", "candidate_002")
      ) |>
      dplyr::mutate(
        converged = TRUE,
        normalized_loss = dplyr::case_when(
          .data[["budget_order"]] == 2L & .data[["repeat_id"]] == 1L &
            .data[["candidate_id"]] == "candidate_002" ~ 0.25,
          .data[["candidate_id"]] == "candidate_002" ~ 0.19,
          .default = 0.2
        )
      )

    res <-
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_benchmark,
        budget_order = 3L,
        screening_candidate_id = "candidate_001"
      )

    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_candidate_id),
      "candidate_002"
    )
    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_reference_budget_order),
      2L
    )
    testthat::expect_false(dplyr::pull(res, confirmation_switch_confirmed))
  }
)

testthat::test_that(
  "evaluate_sjsdm_cv_confirmation_switch() needs complete rungs",
  {
    data_benchmark <-
      tidyr::crossing(
        budget_order = 1:2,
        repeat_id = 1:2,
        fold_id = 1:5,
        candidate_id = base::c("candidate_001", "candidate_002")
      ) |>
      dplyr::mutate(
        converged = !(
          .data[["budget_order"]] == 2L &
            .data[["candidate_id"]] == "candidate_001" &
            .data[["fold_id"]] == 4L
        ),
        normalized_loss = dplyr::if_else(
          .data[["candidate_id"]] == "candidate_002", 0.19, 0.2
        )
      )
    data_missing_fold <-
      data_benchmark |>
      dplyr::mutate(converged = TRUE) |>
      dplyr::filter(
        !(.data[["budget_order"]] == 1L & .data[["fold_id"]] == 5L)
      )

    res_not_converged <-
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_benchmark,
        budget_order = 2L,
        screening_candidate_id = "candidate_001"
      )
    res_missing_reference_fold <-
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_missing_fold,
        budget_order = 2L,
        screening_candidate_id = "candidate_001"
      )

    testthat::expect_equal(
      dplyr::pull(res_not_converged, confirmation_switch_candidate_id),
      NA_character_
    )
    testthat::expect_false(
      dplyr::pull(res_not_converged, confirmation_switch_confirmed)
    )
    testthat::expect_equal(
      dplyr::pull(
        res_missing_reference_fold,
        confirmation_switch_reference_budget_order
      ),
      NA_integer_
    )
    testthat::expect_false(
      dplyr::pull(res_missing_reference_fold, confirmation_switch_confirmed)
    )
  }
)

testthat::test_that(
  "evaluate_sjsdm_cv_confirmation_switch() ignores later rungs",
  {
    data_benchmark <-
      tidyr::crossing(
        budget_order = 1:3,
        repeat_id = 1:2,
        fold_id = 1:5,
        candidate_id = base::c("candidate_001", "candidate_002")
      ) |>
      dplyr::mutate(
        converged = TRUE,
        normalized_loss = dplyr::if_else(
          .data[["candidate_id"]] == "candidate_002", 0.19, 0.2
        )
      )

    res <-
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_benchmark,
        budget_order = 1L,
        screening_candidate_id = "candidate_001"
      )

    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_reference_budget_order),
      NA_integer_
    )
    testthat::expect_false(dplyr::pull(res, confirmation_switch_confirmed))
  }
)

testthat::test_that(
  "evaluate_sjsdm_cv_confirmation_switch() breaks ties by id",
  {
    data_benchmark <-
      tidyr::crossing(
        budget_order = 1:2,
        repeat_id = 1:2,
        fold_id = 1:5,
        candidate_id = base::c(
          "candidate_001",
          "candidate_002",
          "candidate_003"
        )
      ) |>
      dplyr::mutate(
        converged = TRUE,
        normalized_loss = dplyr::if_else(
          .data[["candidate_id"]] == "candidate_001", 0.2, 0.19
        )
      )

    res <-
      evaluate_sjsdm_cv_confirmation_switch(
        data_confirmation_benchmark = data_benchmark,
        budget_order = 2L,
        screening_candidate_id = "candidate_001"
      )

    testthat::expect_equal(
      dplyr::pull(res, confirmation_switch_candidate_id),
      "candidate_002"
    )
    testthat::expect_true(dplyr::pull(res, confirmation_switch_confirmed))
  }
)
