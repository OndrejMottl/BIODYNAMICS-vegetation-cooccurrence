# Pair similarities simulated from the exponential-plus-floor decay with
#   known parameters: every pair of slices 0 to 20 000 years at 500-year
#   steps, with Gaussian noise; the global random-number state is left
#   unchanged
build_association_decay_fixture <- function(
  s0 = 0.6,
  floor = 0.1,
  half_life = 2000,
  noise_sd = 0.02,
  seed = 900723L
) {
  vec_ages <-
    base::seq(from = 0, to = 20000, by = 500)

  data_pairs_grid <-
    tidyr::expand_grid(
      age_1 = vec_ages,
      age_2 = vec_ages
    ) |>
    dplyr::filter(.data[["age_1"]] < .data[["age_2"]]) |>
    dplyr::mutate(
      record_id_1 = stringr::str_c("slice_", .data[["age_1"]]),
      record_id_2 = stringr::str_c("slice_", .data[["age_2"]]),
      separation = .data[["age_2"]] - .data[["age_1"]]
    )

  vec_noise <-
    withr::with_seed(
      seed = seed,
      code = stats::rnorm(
        n = base::nrow(data_pairs_grid),
        sd = noise_sd
      )
    )

  res <-
    data_pairs_grid |>
    dplyr::mutate(
      similarity = floor + (s0 - floor) *
        base::exp(-.data[["separation"]] * base::log(2) / half_life) +
        vec_noise
    )

  return(res)
}
