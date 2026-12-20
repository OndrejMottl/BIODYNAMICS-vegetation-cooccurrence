#' @title Prepare the Model Input of an Association Replicate Refit
#' @description
#' Returns the production model input of a replicate refit: unchanged for
#' a seed replicate, or with a random subset of the taxa for a
#' taxon-subset refit.
#' @param data_model_input
#' The production model input, a list with the matrix
#' `data_community_to_fit` (samples x taxa, named columns) and the other
#' elements that [fit_jsdm_model()] reads.
#' @param subset_fraction
#' Numeric scalar between 0 and 1, the share of the taxa to keep, or `NA`
#' to keep every taxon.
#' @param subset_seed
#' Integer scalar, the seed of the taxon draw. Required when
#' `subset_fraction` is not `NA`.
#' @param min_n_taxa
#' Positive integer. A subset with fewer taxa aborts. Default `10L`, the
#' minimum number of shared taxa of the association comparisons.
#' @return
#' The list `data_model_input`, with `data_community_to_fit` restricted to
#' the drawn taxa in their original column order when `subset_fraction` is
#' given.
#' @details
#' The number of taxa kept is `floor(subset_fraction * n_taxa + 0.5)`. The
#' draw runs under [withr::with_seed()], so it is reproducible from
#' `subset_seed` and leaves the global random-number state unchanged. Only
#' the community matrix changes: the samples, the abiotic and the spatial
#' predictors stay the same, so the refit differs from the production fit
#' only in the taxa it holds.
#' @seealso [fit_association_replicate_model()]
#' @examples
#' \dontrun{
#' prepare_association_replicate_input(
#'   data_model_input = data_model_input,
#'   subset_fraction = 0.5,
#'   subset_seed = 900811L
#' )
#' }
#' @export
prepare_association_replicate_input <- function(
  data_model_input,
  subset_fraction = NA_real_,
  subset_seed = NA_integer_,
  min_n_taxa = 10L
) {
  assertthat::assert_that(
    base::is.list(data_model_input) &&
      "data_community_to_fit" %in% base::names(data_model_input),
    msg = "`data_model_input` must be a list with `data_community_to_fit`."
  )

  assertthat::assert_that(
    base::is.numeric(subset_fraction) && base::length(subset_fraction) == 1L,
    msg = "`subset_fraction` must be one number or NA."
  )

  if (
    base::is.na(subset_fraction)
  ) {
    return(data_model_input)
  }

  assertthat::assert_that(
    subset_fraction > 0 && subset_fraction < 1,
    msg = "`subset_fraction` must lie strictly between 0 and 1."
  )

  assertthat::assert_that(
    base::is.numeric(subset_seed) &&
      base::length(subset_seed) == 1L &&
      !base::is.na(subset_seed),
    msg = "`subset_seed` must be one number when a subset is drawn."
  )

  assertthat::assert_that(
    base::is.numeric(min_n_taxa) &&
      base::length(min_n_taxa) == 1L &&
      !base::is.na(min_n_taxa) &&
      min_n_taxa >= 1,
    msg = "`min_n_taxa` must be one positive number."
  )

  mat_community <-
    purrr::chuck(data_model_input, "data_community_to_fit")

  vec_taxon_names <-
    base::colnames(mat_community)

  assertthat::assert_that(
    base::is.character(vec_taxon_names) &&
      base::anyDuplicated(vec_taxon_names) == 0L,
    msg = "`data_community_to_fit` must have unique taxon column names."
  )

  n_taxa_kept <-
    base::floor(subset_fraction * base::length(vec_taxon_names) + 0.5)

  if (
    n_taxa_kept < min_n_taxa
  ) {
    cli::cli_abort(
      c(
        "A subset of {subset_fraction} keeps {n_taxa_kept} of
        {base::length(vec_taxon_names)} taxa, fewer than {min_n_taxa}.",
        "i" = "Use a larger fraction or a model with more taxa."
      )
    )
  }

  vec_taxa_drawn <-
    withr::with_seed(
      seed = subset_seed,
      code = base::sample(x = vec_taxon_names, size = n_taxa_kept)
    )

  vec_taxa_kept <-
    vec_taxon_names[vec_taxon_names %in% vec_taxa_drawn]

  res <-
    purrr::assign_in(
      data_model_input,
      where = "data_community_to_fit",
      value = mat_community[, vec_taxa_kept, drop = FALSE]
    )

  return(res)
}
