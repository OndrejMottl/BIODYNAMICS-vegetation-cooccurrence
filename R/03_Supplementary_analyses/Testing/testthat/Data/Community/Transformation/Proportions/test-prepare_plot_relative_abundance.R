# -- Helpers ---------------------------------------------------------------

build_plot_community_fixture <- function() {
  tibble::tibble(
    dataset_name = base::c(
      "splot_1", "splot_1", "splot_1", "bien_1", "bien_1"
    ),
    sample_name = base::c(
      "plot_cover", "plot_cover", "plot_cover", "plot_count", "plot_count"
    ),
    taxon = base::c("Fagus", "Acer", "Carex", "Quercus", "Pinus"),
    age = 0,
    value = base::c(80, 60, 10, 3, 1)
  )
}

# -- Output ----------------------------------------------------------------

testthat::test_that(
  "prepare_plot_relative_abundance() keeps columns and row order",
  {
    data_input <-
      build_plot_community_fixture()

    res <-
      prepare_plot_relative_abundance(data_community = data_input)

    testthat::expect_s3_class(res, "data.frame")
    testthat::expect_named(res, base::names(data_input))
    testthat::expect_equal(base::nrow(res), base::nrow(data_input))
    testthat::expect_equal(
      dplyr::pull(res, taxon),
      dplyr::pull(data_input, taxon)
    )
    testthat::expect_equal(
      dplyr::pull(res, sample_name),
      dplyr::pull(data_input, sample_name)
    )
  }
)

# -- Functionality ---------------------------------------------------------

testthat::test_that(
  "prepare_plot_relative_abundance() divides cover by the plot total",
  {
    res <-
      prepare_plot_relative_abundance(
        data_community = build_plot_community_fixture()
      ) |>
      dplyr::filter(sample_name == "plot_cover")

    # Cover values may sum to more than 100 per cent
    testthat::expect_equal(
      dplyr::pull(res, value),
      base::c(80, 60, 10) / 150,
      tolerance = 1e-8
    )
  }
)

testthat::test_that(
  "prepare_plot_relative_abundance() divides counts by the plot total",
  {
    res <-
      prepare_plot_relative_abundance(
        data_community = build_plot_community_fixture()
      ) |>
      dplyr::filter(sample_name == "plot_count")

    testthat::expect_equal(
      dplyr::pull(res, value),
      base::c(0.75, 0.25),
      tolerance = 1e-8
    )
  }
)

testthat::test_that(
  "prepare_plot_relative_abundance() gives plot totals of one",
  {
    data_totals <-
      prepare_plot_relative_abundance(
        data_community = build_plot_community_fixture()
      ) |>
      dplyr::summarise(
        total = base::sum(value),
        .by = "sample_name"
      )

    testthat::expect_equal(
      dplyr::pull(data_totals, total),
      base::c(1, 1),
      tolerance = 1e-8
    )
  }
)

testthat::test_that(
  "prepare_plot_relative_abundance() treats plots independently",
  {
    data_input <-
      build_plot_community_fixture()

    res_together <-
      prepare_plot_relative_abundance(data_community = data_input) |>
      dplyr::filter(sample_name == "plot_count")

    res_alone <-
      prepare_plot_relative_abundance(
        data_community = data_input |>
          dplyr::filter(sample_name == "plot_count")
      )

    testthat::expect_equal(res_together, res_alone)
  }
)

testthat::test_that(
  "prepare_plot_relative_abundance() gives one taxon a value of one",
  {
    res <-
      prepare_plot_relative_abundance(
        data_community = build_plot_community_fixture() |>
          dplyr::slice(4L)
      )

    testthat::expect_equal(dplyr::pull(res, value), 1)
  }
)

testthat::test_that(
  "prepare_plot_relative_abundance() keeps zero values at zero",
  {
    res <-
      prepare_plot_relative_abundance(
        data_community = build_plot_community_fixture() |>
          dplyr::mutate(value = base::c(80, 60, 0, 3, 1))
      ) |>
      dplyr::filter(sample_name == "plot_cover")

    testthat::expect_equal(
      dplyr::pull(res, value),
      base::c(80, 60, 0) / 140,
      tolerance = 1e-8
    )
  }
)

testthat::test_that(
  "prepare_plot_relative_abundance() handles many plots",
  {
    base::set.seed(900723)

    data_input <-
      tibble::tibble(
        sample_name = base::rep(
          stringr::str_c("plot_", base::seq_len(500L)),
          each = 10L
        ),
        taxon = base::rep(
          stringr::str_c("taxon_", base::seq_len(10L)),
          times = 500L
        ),
        value = stats::runif(5000L, min = 0.1, max = 100)
      )

    data_totals <-
      prepare_plot_relative_abundance(data_community = data_input) |>
      dplyr::summarise(
        total = base::sum(value),
        .by = "sample_name"
      )

    testthat::expect_equal(base::nrow(data_totals), 500L)
    testthat::expect_equal(
      dplyr::pull(data_totals, total),
      base::rep(1, 500L),
      tolerance = 1e-8
    )
  }
)

# -- Data content ----------------------------------------------------------

testthat::test_that(
  "prepare_plot_relative_abundance() stops on a plot that sums to zero",
  {
    testthat::expect_error(
      prepare_plot_relative_abundance(
        data_community = build_plot_community_fixture() |>
          dplyr::mutate(value = base::c(0, 0, 0, 3, 1))
      ),
      regexp = "sum to zero"
    )
  }
)

testthat::test_that(
  "prepare_plot_relative_abundance() stops on negative or missing values",
  {
    testthat::expect_error(
      prepare_plot_relative_abundance(
        data_community = build_plot_community_fixture() |>
          dplyr::mutate(value = base::c(80, -60, 10, 3, 1))
      ),
      regexp = "negative or missing"
    )
    testthat::expect_error(
      prepare_plot_relative_abundance(
        data_community = build_plot_community_fixture() |>
          dplyr::mutate(value = base::c(80, NA, 10, 3, 1))
      ),
      regexp = "negative or missing"
    )
  }
)

# -- Arguments -------------------------------------------------------------

testthat::test_that(
  "prepare_plot_relative_abundance() validates its input",
  {
    testthat::expect_error(
      prepare_plot_relative_abundance(data_community = "plots"),
      regexp = "must be a data frame"
    )
    testthat::expect_error(
      prepare_plot_relative_abundance(
        data_community = build_plot_community_fixture() |>
          dplyr::select(-"sample_name")
      ),
      regexp = "'sample_name' and 'value'"
    )
    testthat::expect_error(
      prepare_plot_relative_abundance(
        data_community = build_plot_community_fixture() |>
          dplyr::rename(pollen_count = "value")
      ),
      regexp = "'sample_name' and 'value'"
    )
    testthat::expect_error(
      prepare_plot_relative_abundance(
        data_community = build_plot_community_fixture() |>
          dplyr::mutate(value = base::as.character(value))
      ),
      regexp = "must be numeric"
    )
  }
)
