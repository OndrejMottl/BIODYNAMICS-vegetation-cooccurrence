testthat::test_that(
  "save_sjsdm_cv_calibration_group_rows() creates a missing file",
  {
    file_rows <-
      base::tempfile(fileext = ".csv")
    file_direct <-
      base::tempfile(fileext = ".csv")
    data_rows <-
      tibble::tibble(
        analysis_id = "paleo_spatial",
        resolution_id = "genus",
        scale_id = base::c("europe", "eu_r001"),
        n_value = base::c(87.88999999999986, NA),
        note = base::c("a,b", NA_character_)
      )

    res <-
      save_sjsdm_cv_calibration_group_rows(
        data_rows = data_rows,
        file = file_rows,
        vec_group_ids = "paleo_spatial_genus"
      )
    readr::write_csv(data_rows, file_direct, na = "NA")

    testthat::expect_true(base::file.exists(file_rows))
    testthat::expect_identical(
      base::readLines(file_rows),
      base::readLines(file_direct)
    )
    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_true(
      base::all(purrr::map_lgl(res, base::is.character))
    )
    testthat::expect_equal(base::nrow(res), 2L)
  }
)

testthat::test_that(
  "save_sjsdm_cv_calibration_group_rows() equals a full write unscoped",
  {
    file_rows <-
      base::tempfile(fileext = ".csv")
    file_direct <-
      base::tempfile(fileext = ".csv")
    readr::write_csv(
      tibble::tibble(
        analysis_id = base::c("modern_spatial", "paleo_temporal"),
        resolution_id = base::c("family", "genus"),
        scale_id = base::c("america", "asia"),
        n_value = base::c(1, 2)
      ),
      file_rows,
      na = "NA"
    )
    data_rows <-
      tibble::tibble(
        analysis_id = base::c(
          "paleo_temporal", "paleo_spatial", "modern_spatial"
        ),
        resolution_id = base::c("genus", "functional_type", "family"),
        scale_id = base::c("europe", "eu_r001", "europe"),
        n_value = base::c(3, NA, 0.1),
        flag_value = base::c(TRUE, NA, FALSE)
      )

    save_sjsdm_cv_calibration_group_rows(
      data_rows = data_rows,
      file = file_rows,
      vec_group_ids = resolve_sjsdm_cv_calibration_group_ids(
        group_ids_text = ""
      )
    )
    readr::write_csv(data_rows, file_direct, na = "NA")

    testthat::expect_identical(
      base::readLines(file_rows),
      base::readLines(file_direct)
    )
  }
)

testthat::test_that(
  "save_sjsdm_cv_calibration_group_rows() keeps other rows byte-equal",
  {
    file_rows <-
      base::tempfile(fileext = ".csv")
    data_existing <-
      tibble::tibble(
        analysis_id = base::c(
          "modern_spatial", "paleo_spatial", "paleo_spatial",
          "modern_spatial", "paleo_temporal"
        ),
        resolution_id = base::c(
          "genus", "genus", "genus", "functional_type", "genus"
        ),
        scale_id = base::c(
          "europe", "europe", "eu_r001", "eu_r001", "europe"
        ),
        n_value = base::c(87.88999999999986, 1, 2, 1e5, NA),
        note = base::c("x,\"y\"", "old", "old", "NA", ""),
        n_empty = NA
      )
    readr::write_csv(data_existing, file_rows, na = "NA")
    vec_lines_before <-
      base::readLines(file_rows)
    data_rows <-
      tibble::tibble(
        analysis_id = "paleo_spatial",
        resolution_id = "genus",
        scale_id = base::c("europe", "eu_r001", "eu_r002"),
        n_value = base::c(10, 20, 30),
        note = "new",
        n_empty = NA
      )

    res <-
      save_sjsdm_cv_calibration_group_rows(
        data_rows = data_rows,
        file = file_rows,
        vec_group_ids = base::c("paleo_spatial_genus", "paleo_spatial_family")
      )
    vec_lines_after <-
      base::readLines(file_rows)

    testthat::expect_identical(vec_lines_after[[1L]], vec_lines_before[[1L]])
    testthat::expect_identical(vec_lines_after[[2L]], vec_lines_before[[2L]])
    testthat::expect_identical(
      vec_lines_after[5:7],
      base::c(
        "paleo_spatial,genus,eu_r002,30,new,NA",
        vec_lines_before[[5L]],
        vec_lines_before[[6L]]
      )
    )
    testthat::expect_identical(
      vec_lines_after[3:4],
      base::c(
        "paleo_spatial,genus,europe,10,new,NA",
        "paleo_spatial,genus,eu_r001,20,new,NA"
      )
    )
    testthat::expect_length(vec_lines_after, 7L)
    testthat::expect_identical(
      dplyr::pull(res, scale_id),
      base::c("europe", "europe", "eu_r001", "eu_r002", "eu_r001", "europe")
    )
  }
)

testthat::test_that(
  "save_sjsdm_cv_calibration_group_rows() appends a new group",
  {
    file_rows <-
      base::tempfile(fileext = ".csv")
    readr::write_csv(
      tibble::tibble(
        analysis_id = "modern_spatial",
        resolution_id = "genus",
        scale_id = "europe",
        n_value = 1
      ),
      file_rows,
      na = "NA"
    )

    save_sjsdm_cv_calibration_group_rows(
      data_rows = tibble::tibble(
        analysis_id = "paleo_temporal",
        resolution_id = "genus",
        scale_id = "america",
        n_value = 2
      ),
      file = file_rows,
      vec_group_ids = "paleo_temporal_genus"
    )

    testthat::expect_identical(
      base::readLines(file_rows),
      base::c(
        "analysis_id,resolution_id,scale_id,n_value",
        "modern_spatial,genus,europe,1",
        "paleo_temporal,genus,america,2"
      )
    )
  }
)

testthat::test_that(
  "save_sjsdm_cv_calibration_group_rows() removes rows for zero input",
  {
    file_rows <-
      base::tempfile(fileext = ".csv")
    data_existing <-
      tibble::tibble(
        analysis_id = base::c("modern_spatial", "paleo_spatial"),
        resolution_id = "genus",
        scale_id = "europe",
        n_value = base::c(1, 2)
      )
    readr::write_csv(data_existing, file_rows, na = "NA")

    res <-
      save_sjsdm_cv_calibration_group_rows(
        data_rows = data_existing[0L, ],
        file = file_rows,
        vec_group_ids = "paleo_spatial_genus"
      )

    testthat::expect_identical(
      base::readLines(file_rows),
      base::c(
        "analysis_id,resolution_id,scale_id,n_value",
        "modern_spatial,genus,europe,1"
      )
    )
    testthat::expect_equal(base::nrow(res), 1L)
  }
)

testthat::test_that(
  "save_sjsdm_cv_calibration_group_rows() refuses a schema change",
  {
    file_rows <-
      base::tempfile(fileext = ".csv")
    readr::write_csv(
      tibble::tibble(
        analysis_id = base::c("modern_spatial", "paleo_spatial"),
        resolution_id = "genus",
        scale_id = "europe"
      ),
      file_rows,
      na = "NA"
    )
    vec_lines_before <-
      base::readLines(file_rows)

    testthat::expect_error(
      save_sjsdm_cv_calibration_group_rows(
        data_rows = tibble::tibble(
          analysis_id = "paleo_spatial",
          resolution_id = "genus",
          scale_id = "europe",
          n_extra = 1
        ),
        file = file_rows,
        vec_group_ids = "paleo_spatial_genus"
      ),
      regexp = "columns differ"
    )
    testthat::expect_identical(base::readLines(file_rows), vec_lines_before)
  }
)

testthat::test_that(
  "save_sjsdm_cv_calibration_group_rows() replaces a schema in scope",
  {
    file_rows <-
      base::tempfile(fileext = ".csv")
    readr::write_csv(
      tibble::tibble(
        analysis_id = "paleo_spatial",
        resolution_id = "genus",
        scale_id = "europe"
      ),
      file_rows,
      na = "NA"
    )

    save_sjsdm_cv_calibration_group_rows(
      data_rows = tibble::tibble(
        analysis_id = "paleo_spatial",
        resolution_id = "genus",
        scale_id = "europe",
        n_extra = 1
      ),
      file = file_rows,
      vec_group_ids = "paleo_spatial_genus"
    )

    testthat::expect_identical(
      base::readLines(file_rows),
      base::c(
        "analysis_id,resolution_id,scale_id,n_extra",
        "paleo_spatial,genus,europe,1"
      )
    )
  }
)

testthat::test_that(
  "save_sjsdm_cv_calibration_group_rows() rejects out-of-scope rows",
  {
    file_rows <-
      base::tempfile(fileext = ".csv")

    testthat::expect_error(
      save_sjsdm_cv_calibration_group_rows(
        data_rows = tibble::tibble(
          analysis_id = base::c("paleo_spatial", "modern_spatial"),
          resolution_id = "genus"
        ),
        file = file_rows,
        vec_group_ids = "paleo_spatial_genus"
      ),
      regexp = "outside the groups in scope"
    )
    testthat::expect_false(base::file.exists(file_rows))
  }
)

testthat::test_that(
  "save_sjsdm_cv_calibration_group_rows() validates its inputs",
  {
    data_rows <-
      tibble::tibble(
        analysis_id = "paleo_spatial",
        resolution_id = "genus"
      )

    testthat::expect_error(
      save_sjsdm_cv_calibration_group_rows(
        data_rows = base::list(analysis_id = "paleo_spatial"),
        file = base::tempfile(fileext = ".csv"),
        vec_group_ids = "paleo_spatial_genus"
      ),
      regexp = "data_rows"
    )
    testthat::expect_error(
      save_sjsdm_cv_calibration_group_rows(
        data_rows = data_rows,
        file = base::c("a.csv", "b.csv"),
        vec_group_ids = "paleo_spatial_genus"
      ),
      regexp = "file"
    )
    testthat::expect_error(
      save_sjsdm_cv_calibration_group_rows(
        data_rows = data_rows,
        file = base::tempfile(fileext = ".csv"),
        vec_group_ids = "paleo_spatial_species"
      ),
      regexp = "known calibration group"
    )
  }
)

testthat::test_that(
  "save_sjsdm_cv_calibration_group_rows() keeps padded cells unchanged",
  {
    file_rows <-
      base::tempfile(fileext = ".csv")
    base::writeLines(
      base::c(
        "analysis_id,resolution_id,scale_id,note",
        "modern_spatial,genus,europe, padded ",
        "paleo_spatial,genus,europe,old"
      ),
      file_rows
    )

    save_sjsdm_cv_calibration_group_rows(
      data_rows = tibble::tibble(
        analysis_id = "paleo_spatial",
        resolution_id = "genus",
        scale_id = "europe",
        note = " new "
      ),
      file = file_rows,
      vec_group_ids = "paleo_spatial_genus"
    )

    testthat::expect_identical(
      base::readLines(file_rows),
      base::c(
        "analysis_id,resolution_id,scale_id,note",
        "modern_spatial,genus,europe, padded ",
        "paleo_spatial,genus,europe, new "
      )
    )
  }
)
