testthat::test_that(
  "save_sjsdm_cv_spatial_fit_budgets() updates in-scope tables only",
  {
    path_model_tuning <-
      base::tempfile("tuning_")
    path_backup <-
      base::tempfile("backup_")
    base::dir.create(path_model_tuning)
    data_table <-
      tibble::tibble(
        scale_id = base::c("europe", "america"),
        n_iter = base::c(600, 1600),
        n_step_size = NA,
        n_sampling = base::c(200, 100),
        n_samples_anova = 500,
        n_early_stopping = base::c(NA, 0),
        cv_n_iter_initial = 500,
        cv_n_iter_max = 2000,
        cv_n_sampling = 200,
        cv_n_step_size = NA,
        cv_n_early_stopping = NA
      )
    vec_files <-
      base::file.path(
        path_model_tuning,
        base::c(
          "model_tuning_paleo_spatial_genus.csv",
          "model_tuning_paleo_spatial_family.csv",
          "model_tuning_paleo_spatial_ft.csv",
          "model_tuning_modern_spatial_genus.csv"
        )
      )
    purrr::walk(vec_files, ~ readr::write_csv(data_table, .x, na = "NA"))
    list_lines_before <-
      purrr::map(vec_files, base::readLines)
    data_assigned <-
      tibble::tibble(
        analysis_id = base::c(
          "paleo_spatial", "paleo_spatial", "paleo_spatial",
          "paleo_spatial", "paleo_temporal"
        ),
        tier_id = base::c(
          "continental", "continental", "continental", "continental",
          "continental"
        ),
        continent_id = base::c(
          "europe", "america", "europe", "america", "asia"
        ),
        resolution_id = base::c("genus", "genus", "family", "family", "genus"),
        scale_id = base::c("europe", "america", "europe", "america", "asia"),
        cv_n_iter_initial = base::c(1000L, 1000L, 500L, 500L, 1000L),
        cv_n_iter_max = base::c(4000L, 4000L, 2000L, 2000L, 4000L),
        cv_n_sampling = 200L,
        cv_n_step_size = NA_real_,
        cv_n_early_stopping = NA_integer_
      )

    res <-
      save_sjsdm_cv_spatial_fit_budgets(
        data_assigned = data_assigned,
        vec_group_ids = base::c(
          "paleo_spatial_genus",
          "paleo_spatial_family",
          "paleo_temporal_genus"
        ),
        path_model_tuning = path_model_tuning,
        path_backup = path_backup
      )
    list_lines_after <-
      purrr::map(vec_files, base::readLines)
    data_genus <-
      readr::read_csv(vec_files[[1L]], show_col_types = FALSE)

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_named(
      res,
      base::c("group_id", "file_tuning", "file_backup", "n_units")
    )
    testthat::expect_identical(
      dplyr::pull(res, group_id),
      base::c("paleo_spatial_genus", "paleo_spatial_family")
    )
    testthat::expect_identical(dplyr::pull(res, n_units), base::c(2L, 2L))
    testthat::expect_identical(list_lines_after[[3L]], list_lines_before[[3L]])
    testthat::expect_identical(list_lines_after[[4L]], list_lines_before[[4L]])
    testthat::expect_identical(
      list_lines_after[[1L]],
      base::c(
        list_lines_before[[1L]][[1L]],
        "europe,600,NA,200,500,NA,1000,4000,200,NA,NA",
        "america,1600,NA,100,500,0,1000,4000,200,NA,NA"
      )
    )
    testthat::expect_identical(
      list_lines_after[[2L]],
      list_lines_before[[2L]]
    )
    testthat::expect_identical(
      dplyr::pull(data_genus, cv_n_iter_max),
      base::c(4000, 4000)
    )
    testthat::expect_identical(
      base::readLines(dplyr::pull(res, file_backup)[[1L]]),
      list_lines_before[[1L]]
    )
  }
)

testthat::test_that(
  "save_sjsdm_cv_spatial_fit_budgets() matches the unscoped rewrite",
  {
    path_model_tuning <-
      base::tempfile("tuning_")
    path_expected <-
      base::tempfile("expected_")
    base::dir.create(path_model_tuning)
    base::dir.create(path_expected)
    data_sources <-
      tidyr::crossing(
        analysis_id = base::c("paleo_spatial", "modern_spatial"),
        resolution_id = base::c("genus", "family", "functional_type")
      ) |>
      dplyr::mutate(
        file_name = stringr::str_c(
          "model_tuning_",
          analysis_id,
          "_",
          dplyr::if_else(
            resolution_id == "functional_type",
            "ft",
            resolution_id
          ),
          ".csv"
        )
      )
    data_table <-
      tibble::tibble(
        scale_id = base::c("europe", "eu_r001", "eu_r001_l002"),
        n_iter = base::c(600, 1600, 2000),
        n_step_size = NA,
        n_sampling = base::c(200, 100, 150),
        n_samples_anova = 500,
        n_early_stopping = base::c(NA, 0, 0),
        cv_n_iter_initial = 500,
        cv_n_iter_max = 2000,
        cv_n_sampling = 200,
        cv_n_step_size = NA,
        cv_n_early_stopping = NA
      )
    purrr::walk(
      dplyr::pull(data_sources, file_name),
      ~ readr::write_csv(
        data_table,
        base::file.path(path_model_tuning, .x),
        na = "NA"
      )
    )
    data_assigned <-
      data_sources |>
      dplyr::select(analysis_id, resolution_id) |>
      tidyr::crossing(
        scale_id = base::c("europe", "eu_r001", "eu_r001_l002")
      ) |>
      dplyr::mutate(
        cv_n_iter_initial = base::rep(
          base::c(250L, 500L, 1000L),
          length.out = dplyr::n()
        ),
        cv_n_iter_max = 4L * cv_n_iter_initial,
        cv_n_sampling = 200L,
        cv_n_step_size = NA_real_,
        cv_n_early_stopping = NA_integer_
      )
    purrr::pwalk(
      data_sources,
      ~ {
        data_budget <-
          data_assigned |>
          dplyr::filter(
            analysis_id == ..1,
            resolution_id == ..2
          ) |>
          dplyr::select(scale_id, dplyr::starts_with("cv_n_"))
        readr::read_csv(
          base::file.path(path_model_tuning, ..3),
          show_col_types = FALSE
        ) |>
          dplyr::select(-dplyr::starts_with("cv_n_")) |>
          dplyr::left_join(data_budget, by = "scale_id") |>
          readr::write_csv(base::file.path(path_expected, ..3), na = "NA")
      }
    )

    res <-
      save_sjsdm_cv_spatial_fit_budgets(
        data_assigned = data_assigned,
        vec_group_ids = resolve_sjsdm_cv_calibration_group_ids(
          group_ids_text = ""
        ),
        path_model_tuning = path_model_tuning,
        path_backup = base::tempfile("backup_")
      )

    testthat::expect_equal(base::nrow(res), 6L)
    purrr::walk(
      dplyr::pull(data_sources, file_name),
      ~ testthat::expect_identical(
        base::readLines(base::file.path(path_model_tuning, .x)),
        base::readLines(base::file.path(path_expected, .x))
      )
    )
  }
)

testthat::test_that(
  "save_sjsdm_cv_spatial_fit_budgets() refuses incomplete budgets",
  {
    path_model_tuning <-
      base::tempfile("tuning_")
    base::dir.create(path_model_tuning)
    file_genus <-
      base::file.path(
        path_model_tuning,
        "model_tuning_paleo_spatial_genus.csv"
      )
    readr::write_csv(
      tibble::tibble(
        scale_id = base::c("europe", "america"),
        n_iter = 600,
        cv_n_iter_initial = 500,
        cv_n_iter_max = 2000,
        cv_n_sampling = 200,
        cv_n_step_size = NA,
        cv_n_early_stopping = NA
      ),
      file_genus,
      na = "NA"
    )
    vec_lines_before <-
      base::readLines(file_genus)
    data_assigned <-
      tibble::tibble(
        analysis_id = "paleo_spatial",
        resolution_id = "genus",
        scale_id = base::c("europe", "america"),
        cv_n_iter_initial = 1000L,
        cv_n_iter_max = 4000L,
        cv_n_sampling = 200L,
        cv_n_step_size = NA_real_,
        cv_n_early_stopping = NA_integer_
      )

    testthat::expect_error(
      save_sjsdm_cv_spatial_fit_budgets(
        data_assigned = data_assigned[1L, ],
        vec_group_ids = "paleo_spatial_genus",
        path_model_tuning = path_model_tuning,
        path_backup = base::tempfile("backup_")
      ),
      regexp = "america"
    )
    testthat::expect_error(
      save_sjsdm_cv_spatial_fit_budgets(
        data_assigned = dplyr::bind_rows(
          data_assigned,
          dplyr::mutate(data_assigned[1L, ], scale_id = "asia")
        ),
        vec_group_ids = "paleo_spatial_genus",
        path_model_tuning = path_model_tuning,
        path_backup = base::tempfile("backup_")
      ),
      regexp = "asia"
    )
    testthat::expect_error(
      save_sjsdm_cv_spatial_fit_budgets(
        data_assigned = dplyr::bind_rows(data_assigned, data_assigned[1L, ]),
        vec_group_ids = "paleo_spatial_genus",
        path_model_tuning = path_model_tuning,
        path_backup = base::tempfile("backup_")
      ),
      regexp = "exactly one budget"
    )
    testthat::expect_error(
      save_sjsdm_cv_spatial_fit_budgets(
        data_assigned = dplyr::mutate(
          data_assigned,
          cv_n_iter_initial = base::c(1000L, NA)
        ),
        vec_group_ids = "paleo_spatial_genus",
        path_model_tuning = path_model_tuning,
        path_backup = base::tempfile("backup_")
      ),
      regexp = "finite"
    )
    testthat::expect_identical(base::readLines(file_genus), vec_lines_before)
  }
)

testthat::test_that(
  "save_sjsdm_cv_spatial_fit_budgets() never overwrites a backup",
  {
    path_model_tuning <-
      base::tempfile("tuning_")
    path_backup <-
      base::tempfile("backup_")
    base::dir.create(path_model_tuning)
    base::dir.create(path_backup)
    file_genus <-
      base::file.path(
        path_model_tuning,
        "model_tuning_paleo_spatial_genus.csv"
      )
    readr::write_csv(
      tibble::tibble(
        scale_id = "europe",
        cv_n_iter_initial = 500,
        cv_n_iter_max = 2000,
        cv_n_sampling = 200,
        cv_n_step_size = NA,
        cv_n_early_stopping = NA
      ),
      file_genus,
      na = "NA"
    )
    vec_lines_before <-
      base::readLines(file_genus)
    base::writeLines(
      "earlier backup",
      base::file.path(path_backup, "model_tuning_paleo_spatial_genus.csv")
    )

    testthat::expect_error(
      save_sjsdm_cv_spatial_fit_budgets(
        data_assigned = tibble::tibble(
          analysis_id = "paleo_spatial",
          resolution_id = "genus",
          scale_id = "europe",
          cv_n_iter_initial = 1000L,
          cv_n_iter_max = 4000L,
          cv_n_sampling = 200L,
          cv_n_step_size = NA_real_,
          cv_n_early_stopping = NA_integer_
        ),
        vec_group_ids = "paleo_spatial_genus",
        path_model_tuning = path_model_tuning,
        path_backup = path_backup
      ),
      regexp = "backup"
    )
    testthat::expect_identical(base::readLines(file_genus), vec_lines_before)
    testthat::expect_identical(
      base::readLines(
        base::file.path(path_backup, "model_tuning_paleo_spatial_genus.csv")
      ),
      "earlier backup"
    )
  }
)

testthat::test_that(
  "save_sjsdm_cv_spatial_fit_budgets() skips a temporal-only scope",
  {
    path_model_tuning <-
      base::tempfile("tuning_")
    base::dir.create(path_model_tuning)

    res <-
      save_sjsdm_cv_spatial_fit_budgets(
        data_assigned = tibble::tibble(
          analysis_id = "paleo_temporal",
          resolution_id = "genus",
          scale_id = "europe",
          cv_n_iter_initial = 500L,
          cv_n_iter_max = 2000L,
          cv_n_sampling = 200L,
          cv_n_step_size = NA_real_,
          cv_n_early_stopping = NA_integer_
        ),
        vec_group_ids = "paleo_temporal_genus",
        path_model_tuning = path_model_tuning,
        path_backup = base::tempfile("backup_")
      )

    testthat::expect_equal(base::nrow(res), 0L)
    testthat::expect_named(
      res,
      base::c("group_id", "file_tuning", "file_backup", "n_units")
    )
    testthat::expect_length(base::list.files(path_model_tuning), 0L)
  }
)

testthat::test_that(
  "save_sjsdm_cv_spatial_fit_budgets() validates its inputs",
  {
    data_assigned <-
      tibble::tibble(
        analysis_id = "paleo_spatial",
        resolution_id = "genus",
        scale_id = "europe",
        cv_n_iter_initial = 500L,
        cv_n_iter_max = 2000L,
        cv_n_sampling = 200L,
        cv_n_step_size = NA_real_,
        cv_n_early_stopping = NA_integer_
      )

    testthat::expect_error(
      save_sjsdm_cv_spatial_fit_budgets(
        data_assigned = dplyr::select(data_assigned, -cv_n_sampling),
        vec_group_ids = "paleo_spatial_genus",
        path_model_tuning = base::tempdir(),
        path_backup = base::tempfile()
      ),
      regexp = "data_assigned"
    )
    testthat::expect_error(
      save_sjsdm_cv_spatial_fit_budgets(
        data_assigned = data_assigned,
        vec_group_ids = "paleo_spatial_genus",
        path_model_tuning = base::tempfile("absent_"),
        path_backup = base::tempfile()
      ),
      regexp = "path_model_tuning"
    )
    testthat::expect_error(
      save_sjsdm_cv_spatial_fit_budgets(
        data_assigned = data_assigned,
        vec_group_ids = "spatial_genus",
        path_model_tuning = base::tempdir(),
        path_backup = base::tempfile()
      ),
      regexp = "known calibration group"
    )
  }
)

testthat::test_that(
  "save_sjsdm_cv_spatial_fit_budgets() keeps padded cells unchanged",
  {
    path_model_tuning <-
      base::tempfile("tuning_")
    base::dir.create(path_model_tuning)
    file_tuning <-
      base::file.path(
        path_model_tuning,
        "model_tuning_paleo_spatial_genus.csv"
      )
    base::writeLines(
      base::c(
        stringr::str_c(
          "scale_id,note,cv_n_iter_initial,cv_n_iter_max,cv_n_sampling,",
          "cv_n_step_size,cv_n_early_stopping"
        ),
        "europe, padded ,500,2000,200,NA,NA"
      ),
      file_tuning
    )

    save_sjsdm_cv_spatial_fit_budgets(
      data_assigned = tibble::tibble(
        analysis_id = "paleo_spatial",
        tier_id = "continental",
        continent_id = "europe",
        resolution_id = "genus",
        scale_id = "europe",
        cv_n_iter_initial = 1000L,
        cv_n_iter_max = 4000L,
        cv_n_sampling = 200L,
        cv_n_step_size = NA_real_,
        cv_n_early_stopping = NA_integer_
      ),
      vec_group_ids = "paleo_spatial_genus",
      path_model_tuning = path_model_tuning,
      path_backup = base::tempfile("backup_")
    )

    testthat::expect_identical(
      base::readLines(file_tuning)[[2L]],
      "europe, padded ,1000,4000,200,NA,NA"
    )
  }
)
