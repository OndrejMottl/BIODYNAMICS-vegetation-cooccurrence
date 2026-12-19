#' @title Draw Random Subsets of Shared Taxa for Rarefied Similarity
#' @description
#' Draws a fixed number of random subsets of the same size from a set of
#' shared taxa, reproducibly from a seed, without changing the global
#' random-number state.
#' @param vec_taxon_names_shared
#' Character vector of unique taxon names (the taxa shared by two models).
#' @param n_rarefied_taxa
#' Integer of at least 3 and at most `length(vec_taxon_names_shared)`.
#' The size of each subset.
#' @param n_rarefied_subsets
#' Positive integer. The number of subsets.
#' @param seed
#' Integer seed.
#' @return
#' A list of `n_rarefied_subsets` character vectors, each with
#' `n_rarefied_taxa` sorted taxon names.
#' @details
#' The taxa are sorted before sampling, so the subsets depend only on the
#' set of shared taxa and the seed, not on their input order.
#' @seealso [compute_association_similarity()]
#' @examples
#' \dontrun{
#' build_association_rarefied_subsets(
#'   vec_taxon_names_shared = vec_shared,
#'   n_rarefied_taxa = 15L,
#'   n_rarefied_subsets = 100L,
#'   seed = 1234L
#' )
#' }
#' @export
build_association_rarefied_subsets <- function(
  vec_taxon_names_shared,
  n_rarefied_taxa,
  n_rarefied_subsets = 100L,
  seed = 1234L
) {
  assertthat::assert_that(
    base::is.character(vec_taxon_names_shared) &&
      !base::anyNA(vec_taxon_names_shared),
    msg = "`vec_taxon_names_shared` must be a character vector without NA."
  )

  assertthat::assert_that(
    base::anyDuplicated(vec_taxon_names_shared) == 0L,
    msg = "`vec_taxon_names_shared` must hold unique taxon names."
  )

  assertthat::assert_that(
    base::is.numeric(n_rarefied_taxa) &&
      base::length(n_rarefied_taxa) == 1L &&
      !base::is.na(n_rarefied_taxa) &&
      n_rarefied_taxa == base::round(n_rarefied_taxa) &&
      n_rarefied_taxa >= 3 &&
      n_rarefied_taxa <= base::length(vec_taxon_names_shared),
    msg = stringr::str_c(
      "`n_rarefied_taxa` must be one whole number of at least 3 and at ",
      "most the number of shared taxa."
    )
  )

  assertthat::assert_that(
    base::is.numeric(n_rarefied_subsets) &&
      base::length(n_rarefied_subsets) == 1L &&
      !base::is.na(n_rarefied_subsets) &&
      n_rarefied_subsets == base::round(n_rarefied_subsets) &&
      n_rarefied_subsets >= 1,
    msg = "`n_rarefied_subsets` must be one positive whole number."
  )

  assertthat::assert_that(
    base::is.numeric(seed) && base::length(seed) == 1L && !base::is.na(seed),
    msg = "`seed` must be one number."
  )

  vec_taxon_names_sorted <-
    base::sort(vec_taxon_names_shared, method = "radix")

  res <-
    withr::with_seed(
      seed = seed,
      code = base::seq_len(n_rarefied_subsets) |>
        purrr::map(
          .f = ~ base::sample(
            x = vec_taxon_names_sorted,
            size = n_rarefied_taxa,
            replace = FALSE
          ) |>
            base::sort(method = "radix")
        )
    )

  return(res)
}
