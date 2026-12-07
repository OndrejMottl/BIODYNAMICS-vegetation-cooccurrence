#----------------------------------------------------------#
# Fixture network -----
#----------------------------------------------------------#

# a -> b -> x_genus -> y_genus; b -> x_functional_type;
#   d -> c -> x_functional_type; a -> flag (shared end point);
#   x_genus and x_functional_type -> combo (needs both resolutions)

vec_fixture_target_names <-
  base::c(
    "a", "b", "c", "d", "flag", "x_genus", "y_genus",
    "x_functional_type", "combo"
  )

data_fixture_edges <-
  tibble::tibble(
    from = base::c(
      "a", "b", "x_genus", "b", "d", "c", "a", "x_genus",
      "x_functional_type"
    ),
    to = base::c(
      "b", "x_genus", "y_genus", "x_functional_type", "c",
      "x_functional_type", "flag", "combo", "combo"
    )
  )


#----------------------------------------------------------#
# Selection -----
#----------------------------------------------------------#

testthat::test_that(
  "select_pipeline_target_names_for_resolutions() drops other branches",
  {
    res <-
      select_pipeline_target_names_for_resolutions(
        data_network_edges = data_fixture_edges,
        vec_target_names = vec_fixture_target_names,
        vec_resolution_ids = "genus",
        vec_all_resolution_ids = base::c("genus", "functional_type")
      )

    testthat::expect_identical(
      res,
      base::c("a", "b", "flag", "x_genus", "y_genus")
    )
  }
)

testthat::test_that(
  "select_pipeline_target_names_for_resolutions() keeps shared inputs",
  {
    res <-
      select_pipeline_target_names_for_resolutions(
        data_network_edges = data_fixture_edges,
        vec_target_names = vec_fixture_target_names,
        vec_resolution_ids = "functional_type",
        vec_all_resolution_ids = base::c("genus", "functional_type")
      )

    testthat::expect_identical(
      res,
      base::c("a", "b", "c", "d", "flag", "x_functional_type")
    )
  }
)

testthat::test_that(
  "select_pipeline_target_names_for_resolutions() keeps all when complete",
  {
    res <-
      select_pipeline_target_names_for_resolutions(
        data_network_edges = data_fixture_edges,
        vec_target_names = vec_fixture_target_names,
        vec_resolution_ids = base::c("functional_type", "genus"),
        vec_all_resolution_ids = base::c("genus", "functional_type")
      )

    testthat::expect_identical(res, vec_fixture_target_names)
  }
)

testthat::test_that(
  "select_pipeline_target_names_for_resolutions() matches whole suffixes",
  {
    data_edges <-
      tibble::tibble(
        from = base::c("a", "a"),
        to = base::c("x_subgenus", "x_genus")
      )

    res <-
      select_pipeline_target_names_for_resolutions(
        data_network_edges = data_edges,
        vec_target_names = base::c("a", "x_subgenus", "x_genus"),
        vec_resolution_ids = "family",
        vec_all_resolution_ids = base::c("genus", "family")
      )

    testthat::expect_identical(res, base::c("a", "x_subgenus"))
  }
)

testthat::test_that(
  "select_pipeline_target_names_for_resolutions() ignores foreign edges",
  {
    data_edges <-
      dplyr::bind_rows(
        data_fixture_edges,
        tibble::tibble(from = "outside", to = "a")
      )

    res <-
      select_pipeline_target_names_for_resolutions(
        data_network_edges = data_edges,
        vec_target_names = vec_fixture_target_names,
        vec_resolution_ids = "genus",
        vec_all_resolution_ids = base::c("genus", "functional_type")
      )

    testthat::expect_identical(
      res,
      base::c("a", "b", "flag", "x_genus", "y_genus")
    )
  }
)


testthat::test_that(
  "select_pipeline_target_names_for_resolutions() drops named exclusions",
  {
    res <-
      select_pipeline_target_names_for_resolutions(
        data_network_edges = data_fixture_edges,
        vec_target_names = vec_fixture_target_names,
        vec_resolution_ids = "genus",
        vec_all_resolution_ids = base::c("genus", "functional_type"),
        vec_excluded_target_names = base::c("flag", "not_in_pipeline")
      )

    testthat::expect_identical(
      res,
      base::c("a", "b", "x_genus", "y_genus")
    )
  }
)

testthat::test_that(
  "select_pipeline_target_names_for_resolutions() excludes with all kept",
  {
    res <-
      select_pipeline_target_names_for_resolutions(
        data_network_edges = data_fixture_edges,
        vec_target_names = vec_fixture_target_names,
        vec_resolution_ids = base::c("genus", "functional_type"),
        vec_all_resolution_ids = base::c("genus", "functional_type"),
        vec_excluded_target_names = "flag"
      )

    testthat::expect_identical(
      res,
      base::setdiff(vec_fixture_target_names, "flag")
    )
  }
)

testthat::test_that(
  "select_pipeline_target_names_for_resolutions() stops for needed inputs",
  {
    testthat::expect_error(
      select_pipeline_target_names_for_resolutions(
        data_network_edges = data_fixture_edges,
        vec_target_names = vec_fixture_target_names,
        vec_resolution_ids = "functional_type",
        vec_all_resolution_ids = base::c("genus", "functional_type"),
        vec_excluded_target_names = "d"
      ),
      regexp = "selected resolutions depend on excluded targets"
    )
  }
)


#----------------------------------------------------------#
# Input validation -----
#----------------------------------------------------------#

testthat::test_that(
  "select_pipeline_target_names_for_resolutions() validates exclusions",
  {
    testthat::expect_error(
      select_pipeline_target_names_for_resolutions(
        data_network_edges = data_fixture_edges,
        vec_target_names = vec_fixture_target_names,
        vec_resolution_ids = "genus",
        vec_all_resolution_ids = base::c("genus", "functional_type"),
        vec_excluded_target_names = NA_character_
      ),
      regexp = "character vector of names"
    )
  }
)

testthat::test_that(
  "select_pipeline_target_names_for_resolutions() validates edges",
  {
    testthat::expect_error(
      select_pipeline_target_names_for_resolutions(
        data_network_edges = tibble::tibble(source = "a", target = "b"),
        vec_target_names = vec_fixture_target_names,
        vec_resolution_ids = "genus",
        vec_all_resolution_ids = base::c("genus", "functional_type")
      ),
      regexp = "from and to columns"
    )
  }
)

testthat::test_that(
  "select_pipeline_target_names_for_resolutions() validates target names",
  {
    testthat::expect_error(
      select_pipeline_target_names_for_resolutions(
        data_network_edges = data_fixture_edges,
        vec_target_names = base::c("a", "a"),
        vec_resolution_ids = "genus",
        vec_all_resolution_ids = base::c("genus", "functional_type")
      ),
      regexp = "unique non-missing target names"
    )
    testthat::expect_error(
      select_pipeline_target_names_for_resolutions(
        data_network_edges = data_fixture_edges,
        vec_target_names = base::character(),
        vec_resolution_ids = "genus",
        vec_all_resolution_ids = base::c("genus", "functional_type")
      ),
      regexp = "unique non-missing target names"
    )
  }
)

testthat::test_that(
  "select_pipeline_target_names_for_resolutions() validates resolutions",
  {
    testthat::expect_error(
      select_pipeline_target_names_for_resolutions(
        data_network_edges = data_fixture_edges,
        vec_target_names = vec_fixture_target_names,
        vec_resolution_ids = "family",
        vec_all_resolution_ids = base::c("genus", "functional_type")
      ),
      regexp = "subset of vec_all_resolution_ids"
    )
    testthat::expect_error(
      select_pipeline_target_names_for_resolutions(
        data_network_edges = data_fixture_edges,
        vec_target_names = vec_fixture_target_names,
        vec_resolution_ids = base::character(),
        vec_all_resolution_ids = base::c("genus", "functional_type")
      ),
      regexp = "subset of vec_all_resolution_ids"
    )
    testthat::expect_error(
      select_pipeline_target_names_for_resolutions(
        data_network_edges = data_fixture_edges,
        vec_target_names = vec_fixture_target_names,
        vec_resolution_ids = "genus",
        vec_all_resolution_ids = base::c("genus", "genus")
      ),
      regexp = "unique non-empty IDs"
    )
  }
)
