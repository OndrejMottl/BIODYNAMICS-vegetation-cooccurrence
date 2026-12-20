# A random, valid residual correlation matrix of the sjSDM form
#   cov2cor(sigma sigma^T + I) with three latent dimensions, named with the
#   given taxa; the global random-number state is left unchanged
build_association_matrix_fixture <- function(
  vec_taxon_names,
  seed = 900723L
) {
  n_taxa <-
    base::length(vec_taxon_names)

  mat_sigma <-
    withr::with_seed(
      seed = seed,
      code = base::matrix(
        data = stats::rnorm(n = n_taxa * 3L),
        nrow = n_taxa
      )
    )

  mat_correlation <-
    stats::cov2cor(
      mat_sigma %*% base::t(mat_sigma) + base::diag(n_taxa)
    )

  res <-
    base::matrix(
      data = mat_correlation,
      nrow = n_taxa,
      ncol = n_taxa,
      dimnames = base::list(vec_taxon_names, vec_taxon_names)
    )

  return(res)
}
