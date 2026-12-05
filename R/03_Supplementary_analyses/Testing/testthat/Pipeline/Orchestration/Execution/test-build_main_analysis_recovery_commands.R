testthat::test_that(
  "build_main_analysis_recovery_commands() sets and removes variables",
  {
    data_components <-
      tibble::tibble(
        component_id = base::c("03_prepare_local", "07_prepare_europe"),
        script_path = base::c("R/a/03_local.R", "R/a/07_europe.R"),
        arguments = base::list("shared", base::character()),
        environment = base::list(
          base::c(
            BIODYNAMICS_PALEO_RESOLUTION_IDS = "genus,family",
            OTHER_FLAG = "true"
          ),
          base::character()
        )
      )

    res <-
      build_main_analysis_recovery_commands(data_components = data_components)

    testthat::expect_type(res, "character")
    testthat::expect_named(
      res,
      base::c("03_prepare_local", "07_prepare_europe")
    )
    testthat::expect_identical(
      base::unname(res[["03_prepare_local"]]),
      stringr::str_c(
        "$env:BIODYNAMICS_PALEO_RESOLUTION_IDS = \"genus,family\"; ",
        "$env:OTHER_FLAG = \"true\"; ",
        "rig run -r 4.5.1 R/a/03_local.R shared; ",
        "Remove-Item Env:BIODYNAMICS_PALEO_RESOLUTION_IDS; ",
        "Remove-Item Env:OTHER_FLAG"
      )
    )
    testthat::expect_identical(
      base::unname(res[["07_prepare_europe"]]),
      "rig run -r 4.5.1 R/a/07_europe.R"
    )
  }
)

testthat::test_that(
  "build_main_analysis_recovery_commands() accepts missing list-columns",
  {
    res <-
      build_main_analysis_recovery_commands(
        data_components = tibble::tibble(
          component_id = "01_master",
          script_path = "R/02_Main_analyses/02_Model_calibration/master.R"
        ),
        r_command = "Rscript"
      )

    testthat::expect_identical(
      res,
      base::c(
        "01_master" = "Rscript R/02_Main_analyses/02_Model_calibration/master.R"
      )
    )
  }
)

testthat::test_that(
  "build_main_analysis_recovery_commands() validates its inputs",
  {
    testthat::expect_error(
      build_main_analysis_recovery_commands(
        data_components = tibble::tibble(component_id = "x")
      ),
      regexp = "component_id.*script_path"
    )
    testthat::expect_error(
      build_main_analysis_recovery_commands(
        data_components = tibble::tibble(
          component_id = "x",
          script_path = "x.R",
          environment = base::list("unnamed")
        )
      ),
      regexp = "named character"
    )
    testthat::expect_error(
      build_main_analysis_recovery_commands(
        data_components = tibble::tibble(
          component_id = "x",
          script_path = "x.R"
        ),
        r_command = ""
      ),
      regexp = "r_command"
    )
  }
)
