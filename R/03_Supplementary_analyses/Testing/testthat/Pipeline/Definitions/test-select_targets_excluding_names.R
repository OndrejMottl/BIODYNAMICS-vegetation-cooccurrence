testthat::test_that(
  "select_targets_excluding_names() removes one named target",
  {
    list_targets <-
      base::list(
        targets::tar_target(name = "data_first", command = 1L),
        targets::tar_target(name = "data_second", command = 2L),
        targets::tar_target(name = "data_third", command = 3L)
      )

    res <-
      select_targets_excluding_names(
        list_targets = list_targets,
        vec_target_names = "data_second"
      )

    vec_res_names <-
      purrr::map_chr(
        .x = res,
        .f = ~ purrr::chuck(.x, "settings", "name")
      )

    testthat::expect_type(res, "list")
    testthat::expect_length(res, 2L)
    testthat::expect_equal(vec_res_names, base::c("data_first", "data_third"))
    testthat::expect_identical(
      res,
      list_targets[base::c(1L, 3L)]
    )
  }
)

testthat::test_that(
  "select_targets_excluding_names() removes several targets",
  {
    list_targets <-
      base::list(
        targets::tar_target(name = "data_first", command = 1L),
        targets::tar_target(name = "data_second", command = 2L),
        targets::tar_target(name = "data_third", command = 3L)
      )

    res <-
      select_targets_excluding_names(
        list_targets = list_targets,
        vec_target_names = base::c("data_third", "data_first")
      )

    testthat::expect_length(res, 1L)
    testthat::expect_identical(res, list_targets[2L])
  }
)

testthat::test_that(
  "select_targets_excluding_names() aborts on an unknown name",
  {
    list_targets <-
      base::list(
        targets::tar_target(name = "data_first", command = 1L)
      )

    testthat::expect_error(
      select_targets_excluding_names(
        list_targets = list_targets,
        vec_target_names = "data_missing"
      ),
      regexp = "data_missing"
    )
  }
)

testthat::test_that(
  "select_targets_excluding_names() validates its arguments",
  {
    list_targets <-
      base::list(
        targets::tar_target(name = "data_first", command = 1L)
      )

    testthat::expect_error(
      select_targets_excluding_names(
        list_targets = base::list(1L, "a"),
        vec_target_names = "data_first"
      ),
      regexp = "target definitions"
    )

    testthat::expect_error(
      select_targets_excluding_names(
        list_targets = list_targets,
        vec_target_names = 1L
      ),
      regexp = "vec_target_names"
    )

    testthat::expect_error(
      select_targets_excluding_names(
        list_targets = list_targets,
        vec_target_names = base::character()
      ),
      regexp = "vec_target_names"
    )

    testthat::expect_error(
      select_targets_excluding_names(
        list_targets = list_targets,
        vec_target_names = NA_character_
      ),
      regexp = "vec_target_names"
    )
  }
)
