testthat::test_that(
  "resolve_association_ceiling_band() applies the frozen bands",
  {
    res <-
      resolve_association_ceiling_band(
        vec_ceiling = base::c(0.95, 0.85, 0.84, 0.66, 0.65, 0.2, NA),
        threshold_sound = 0.85,
        threshold_noise = 0.65
      )

    testthat::expect_equal(
      res,
      base::c(
        "sound",
        "sound",
        "usable",
        "usable",
        "noise_dominated",
        "noise_dominated",
        NA
      )
    )
  }
)

testthat::test_that(
  "resolve_association_ceiling_band() rejects inverted thresholds",
  {
    testthat::expect_error(
      resolve_association_ceiling_band(
        vec_ceiling = 0.7,
        threshold_sound = 0.6,
        threshold_noise = 0.8
      ),
      regexp = "threshold"
    )
  }
)
