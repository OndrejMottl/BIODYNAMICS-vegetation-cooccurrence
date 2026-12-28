testthat::test_that("units with few sites decide", {
  data_sites <-
    tibble::tibble(
      source_id = c("a", "b", "c", "d"),
      n_sites = c(40, 90, 199, 200)
    )

  testthat::expect_equal(
    select_sjsdm_pooled_ladder_units(data_sites, n_sites_max = 200),
    c("a", "b", "c")
  )
})

testthat::test_that("the smallest units decide when too few qualify", {
  data_sites <-
    tibble::tibble(
      source_id = c("a", "b", "c", "d"),
      n_sites = c(700, 90, 300, 400)
    )

  testthat::expect_equal(
    select_sjsdm_pooled_ladder_units(data_sites, n_sites_max = 200),
    c("b", "c", "d")
  )
})
