# Slice pairs with one ridge slice (14000) among three slices without a
#   covariance penalty, of which 6000 and 12000 have a measured ceiling.
build_association_ridge_ceiling_fixture <- function() {
  res <-
    base::list(
      data_pairs = tibble::tibble(
        continent_id = "europe",
        method = "union_zero",
        age_1 = base::c(6000, 6000, 14000, 9000),
        age_2 = base::c(9000, 12000, 6000, 12000),
        n_sites_1 = base::c(600, 600, 300, 380),
        n_sites_2 = base::c(380, 240, 600, 240),
        lambda_cov_1 = base::c(0, 0, 0.1, 0),
        lambda_cov_2 = 0,
        similarity = base::c(0.6, 0.5, 0.4, 0.45)
      ),
      data_ceiling_unpenalised = tibble::tibble(
        continent_id = "europe",
        method = "union_zero",
        age = base::c(6000, 12000),
        ceiling = base::c(0.9, 0.7)
      ),
      data_ceiling_ridge = tibble::tibble(
        continent_id = "europe",
        method = "union_zero",
        age = 14000,
        ceiling = 0.5
      )
    )

  return(res)
}
