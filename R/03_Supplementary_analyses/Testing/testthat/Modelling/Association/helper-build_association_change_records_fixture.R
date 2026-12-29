# Refit records of 10 taxa in two groups of sites, for the slices of 1 to
#   7 cal ka BP, two divisions and three regions left out. The associations
#   of slice t are a mixture that loses `rate` of its similarity per kyr,
#   plus noise that is separate for each group and region left out.
build_association_change_records_fixture <- function(
  vec_rates = base::c(europe = 0.1, america = 0.02),
  noise = 0.1
) {
  vec_ages <-
    base::seq(1000, 7000, by = 1000)

  vec_taxon_names <-
    stringr::str_c("taxon_", base::letters[1:10])

  mat_upper <-
    base::upper.tri(base::diag(10L))

  res <-
    withr::with_seed(
      seed = 900723L,
      code = tibble::enframe(
        x = vec_rates,
        name = "continent_id",
        value = "rate"
      ) |>
        dplyr::mutate(
          mat_true = .data[["rate"]] |>
            purrr::map(
              .f = ~ base::matrix(stats::rnorm(45L * 7L), ncol = 7L) %*%
                base::chol(
                  base::exp(
                    -.x *
                      base::abs(base::outer(vec_ages, vec_ages, FUN = "-")) /
                      1000
                  ) +
                    base::diag(1e-8, nrow = 7L)
                )
            )
        ) |>
        tidyr::expand_grid(
          division = 1:2,
          site_group = 1:2,
          region_left_out = base::c(NA_integer_, 1:3),
          index_slice = 1:7
        ) |>
        dplyr::mutate(
          age = vec_ages[.data[["index_slice"]]],
          mat_residual_correlation = purrr::map2(
            .x = .data[["mat_true"]],
            .y = .data[["index_slice"]],
            .f = ~ {
              mat_slice <-
                base::matrix(
                  data = 0,
                  nrow = 10L,
                  ncol = 10L,
                  dimnames = base::list(vec_taxon_names, vec_taxon_names)
                )

              mat_slice[mat_upper] <-
                .x[, .y] + stats::rnorm(45L, sd = noise)

              mat_slice + base::t(mat_slice) + base::diag(10L)
            }
          ),
          vec_n_minority = base::list(
            rlang::set_names(
              base::c(base::rep(20, 9L), 3),
              vec_taxon_names
            )
          )
        )
    ) |>
    dplyr::select(-"mat_true", -"rate", -"index_slice")

  return(res)
}
