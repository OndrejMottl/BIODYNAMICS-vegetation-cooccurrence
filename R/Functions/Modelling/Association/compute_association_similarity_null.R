#' @title Compute the Permutation Null of an Association Similarity
#' @description
#' Builds the null distribution of [compute_association_similarity()] for
#' one pair of models by permuting the taxon labels of the second matrix
#' (rows and columns jointly) among the taxa present in that model, and
#' summarises it.
#' @param mat_correlation_1,mat_correlation_2
#' Square numeric matrices without NA, each with identical, unique row and
#' column names (the taxa of one model).
#' @param method,min_shared_taxa,n_rarefied_taxa,n_rarefied_subsets
#' Passed to [compute_association_similarity()].
#' @param n_permutations
#' Positive integer. The number of label permutations.
#' @param seed
#' Integer seed for the permutations; also passed to
#' [compute_association_similarity()], so that the `"rarefied"` mode uses
#' the same subsets as the observed similarity. The global random-number
#' state is left unchanged.
#' @return
#' A one-row tibble with `null_mean` (mean of the permuted similarities),
#' `null_upr_95` (their 97.5th percentile), and `n_permutations` (the
#' number of permutations with a defined similarity).
#' @details
#' Permuting labels within the second model keeps its set of taxa, so the
#' shared and union taxa, and the zero pattern of its union matrix, are
#' unchanged: the null tests the arrangement of the associations given the
#' turnover of taxa. A pair exceeds its null when the observed similarity
#' is above `null_upr_95`.
#' @seealso [compute_association_similarity()]
#' @examples
#' \dontrun{
#' compute_association_similarity_null(
#'   mat_correlation_1 = mat_europe_500,
#'   mat_correlation_2 = mat_europe_1000,
#'   method = "union_zero",
#'   n_permutations = 999L
#' )
#' }
#' @export
compute_association_similarity_null <- function(
  mat_correlation_1,
  mat_correlation_2,
  method = base::c("union_zero", "shared", "rarefied"),
  min_shared_taxa = 10L,
  n_rarefied_taxa = NULL,
  n_rarefied_subsets = 100L,
  n_permutations = 999L,
  seed = 1234L
) {
  method_selected <-
    base::match.arg(method)

  validate_association_correlation_matrix(
    mat_correlation = mat_correlation_2,
    arg_name = "mat_correlation_2"
  )

  assertthat::assert_that(
    base::is.numeric(n_permutations) &&
      base::length(n_permutations) == 1L &&
      !base::is.na(n_permutations) &&
      n_permutations == base::round(n_permutations) &&
      n_permutations >= 1,
    msg = "`n_permutations` must be one positive whole number."
  )

  assertthat::assert_that(
    base::is.numeric(seed) && base::length(seed) == 1L && !base::is.na(seed),
    msg = "`seed` must be one number."
  )

  vec_taxon_names_2 <-
    base::rownames(mat_correlation_2)

  # The subsets of the 'rarefied' mode depend only on the shared taxa and
  #   the seed, which the permutations do not change, so they are drawn once
  list_rarefied_subsets <-
    if (
      method_selected == "rarefied"
    ) {
      validate_association_correlation_matrix(
        mat_correlation = mat_correlation_1,
        arg_name = "mat_correlation_1"
      )

      assertthat::assert_that(
        !base::is.null(n_rarefied_taxa),
        msg = "`n_rarefied_taxa` must be given for the 'rarefied' method."
      )

      build_association_rarefied_subsets(
        vec_taxon_names_shared = base::intersect(
          base::rownames(mat_correlation_1),
          vec_taxon_names_2
        ),
        n_rarefied_taxa = n_rarefied_taxa,
        n_rarefied_subsets = n_rarefied_subsets,
        seed = seed
      )
    } else {
      NULL
    }

  n_taxa_2 <-
    base::length(vec_taxon_names_2)

  list_permuted_names <-
    withr::with_seed(
      seed = seed,
      code = base::seq_len(n_permutations) |>
        purrr::map(
          .f = ~ base::sample(x = vec_taxon_names_2, size = n_taxa_2)
        )
    )

  # Relabelling the rows and columns of the second matrix jointly moves the
  #   associations of each taxon to another taxon of the same model, so its
  #   set of taxa, and therefore the shared and union taxa, stay the same.
  vec_similarity_null <-
    list_permuted_names |>
    purrr::map_dbl(
      .f = ~ compute_association_similarity(
        mat_correlation_1 = mat_correlation_1,
        mat_correlation_2 = base::matrix(
          data = mat_correlation_2,
          nrow = n_taxa_2,
          ncol = n_taxa_2,
          dimnames = base::list(.x, .x)
        ),
        method = method_selected,
        min_shared_taxa = min_shared_taxa,
        n_rarefied_taxa = n_rarefied_taxa,
        n_rarefied_subsets = n_rarefied_subsets,
        seed = seed,
        list_rarefied_subsets = list_rarefied_subsets
      )
    )

  vec_similarity_null_defined <-
    vec_similarity_null[!base::is.na(vec_similarity_null)]

  n_permutations_defined <-
    base::length(vec_similarity_null_defined)

  res <-
    tibble::tibble(
      null_mean = dplyr::if_else(
        condition = n_permutations_defined > 0L,
        true = base::mean(vec_similarity_null_defined),
        false = NA_real_
      ),
      null_upr_95 = stats::quantile(
        x = vec_similarity_null_defined,
        probs = 0.975,
        names = FALSE
      ),
      n_permutations = n_permutations_defined
    )

  return(res)
}
