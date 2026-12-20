#' @title Compute the Similarity of Two Association Matrices
#' @description
#' Computes how similar the residual association structures of two fitted
#' models are, as the correlation between the off-diagonal elements of
#' their taxon x taxon correlation matrices, in one of three modes.
#' @param mat_correlation_1,mat_correlation_2
#' Square numeric matrices without NA, each with identical, unique row and
#' column names (the taxa of one model).
#' @param method
#' Character scalar, one of:
#' * `"union_zero"` (default): both matrices are placed on the union of
#'   their taxa with [build_association_union_matrix()], so that every
#'   pair not estimated in a model is 0, and the Pearson correlation of
#'   the upper-triangle elements is taken. It counts both the rewiring
#'   among shared taxa and the turnover of taxa.
#' * `"shared"`: the Spearman correlation of the upper-triangle elements of
#'   both matrices restricted to the shared taxa (rewiring only).
#' * `"rarefied"`: the `"shared"` statistic on `n_rarefied_subsets` random
#'   subsets of `n_rarefied_taxa` shared taxa; the median over subsets.
#' @param min_shared_taxa
#' Positive integer. The pair is compared only when the two models share
#' at least this many taxa; otherwise the function aborts.
#' @param n_rarefied_taxa
#' Integer of at least 3, at most the number of shared taxa. Size of each
#' random subset in `"rarefied"` mode; ignored in the other modes.
#' @param n_rarefied_subsets
#' Positive integer. Number of random subsets in `"rarefied"` mode.
#' @param seed
#' Integer seed for the random subsets in `"rarefied"` mode. The global
#' random-number state is left unchanged.
#' @param list_rarefied_subsets
#' `NULL` (default) to draw the subsets of `"rarefied"` mode from `seed`,
#' or a list of character vectors, each with `n_rarefied_taxa` shared
#' taxa, to use instead (as drawn once by
#' [compute_association_similarity_null()] for all its permutations).
#' @return
#' A numeric scalar in -1 to 1, or `NA_real_` when one of the compared
#' vectors has no variance (for example, two identity matrices).
#' @details
#' Taxa are matched by name, in sorted order. The result does not depend on
#' the row order of the inputs. The random subsets are drawn with
#' [build_association_rarefied_subsets()], so that the permutation null of
#' [compute_association_similarity_null()] can reuse the same subsets. In
#' `"rarefied"` mode, subsets without variance are left out of the median.
#' @seealso [compute_association_similarity_null()],
#'   [build_association_union_matrix()]
#' @examples
#' \dontrun{
#' compute_association_similarity(
#'   mat_correlation_1 = mat_europe_500,
#'   mat_correlation_2 = mat_europe_1000,
#'   method = "shared"
#' )
#' }
#' @export
compute_association_similarity <- function(
  mat_correlation_1,
  mat_correlation_2,
  method = base::c("union_zero", "shared", "rarefied"),
  min_shared_taxa = 10L,
  n_rarefied_taxa = NULL,
  n_rarefied_subsets = 100L,
  seed = 1234L,
  list_rarefied_subsets = NULL
) {
  method_selected <-
    base::match.arg(method)

  validate_association_correlation_matrix(
    mat_correlation = mat_correlation_1,
    arg_name = "mat_correlation_1"
  )

  validate_association_correlation_matrix(
    mat_correlation = mat_correlation_2,
    arg_name = "mat_correlation_2"
  )

  assertthat::assert_that(
    base::is.numeric(min_shared_taxa) &&
      base::length(min_shared_taxa) == 1L &&
      !base::is.na(min_shared_taxa) &&
      min_shared_taxa == base::round(min_shared_taxa) &&
      min_shared_taxa >= 1,
    msg = "`min_shared_taxa` must be one positive whole number."
  )

  assertthat::assert_that(
    method_selected != "rarefied" || !base::is.null(n_rarefied_taxa),
    msg = "`n_rarefied_taxa` must be given for the 'rarefied' method."
  )

  vec_taxon_names_1 <-
    base::rownames(mat_correlation_1)

  vec_taxon_names_2 <-
    base::rownames(mat_correlation_2)

  vec_taxon_names_shared <-
    base::intersect(vec_taxon_names_1, vec_taxon_names_2) |>
    base::sort(method = "radix")

  n_shared_taxa <-
    base::length(vec_taxon_names_shared)

  if (
    n_shared_taxa < min_shared_taxa
  ) {
    cli::cli_abort(
      c(
        "The two models share {n_shared_taxa} taxa, fewer than
        `min_shared_taxa` ({min_shared_taxa}).",
        "i" = "Pairs under the minimum are not compared."
      )
    )
  }

  # A vector without variance (for example, the off-diagonal of an identity
  #   matrix) has no defined correlation; stats::cor() then returns NA with
  #   a warning, which is the only warning it can give on finite input.
  if (
    method_selected == "union_zero"
  ) {
    vec_taxon_names_union <-
      base::union(vec_taxon_names_1, vec_taxon_names_2) |>
      base::sort(method = "radix")

    mat_union_1 <-
      build_association_union_matrix(
        mat_correlation = mat_correlation_1,
        vec_taxon_names_union = vec_taxon_names_union
      )

    mat_union_2 <-
      build_association_union_matrix(
        mat_correlation = mat_correlation_2,
        vec_taxon_names_union = vec_taxon_names_union
      )

    mat_upper <-
      base::upper.tri(mat_union_1)

    res <-
      base::suppressWarnings(
        stats::cor(
          x = mat_union_1[mat_upper],
          y = mat_union_2[mat_upper],
          method = "pearson"
        )
      )
  }

  if (
    method_selected == "shared"
  ) {
    mat_shared_1 <-
      mat_correlation_1[vec_taxon_names_shared, vec_taxon_names_shared]

    mat_shared_2 <-
      mat_correlation_2[vec_taxon_names_shared, vec_taxon_names_shared]

    mat_upper <-
      base::upper.tri(mat_shared_1)

    res <-
      base::suppressWarnings(
        stats::cor(
          x = mat_shared_1[mat_upper],
          y = mat_shared_2[mat_upper],
          method = "spearman"
        )
      )
  }

  if (
    method_selected == "rarefied"
  ) {
    list_subsets <-
      if (
        base::is.null(list_rarefied_subsets)
      ) {
        build_association_rarefied_subsets(
          vec_taxon_names_shared = vec_taxon_names_shared,
          n_rarefied_taxa = n_rarefied_taxa,
          n_rarefied_subsets = n_rarefied_subsets,
          seed = seed
        )
      } else {
        list_rarefied_subsets
      }

    assertthat::assert_that(
      base::is.list(list_subsets) &&
        base::length(list_subsets) >= 1L &&
        base::all(
          purrr::map_lgl(
            .x = list_subsets,
            .f = ~ base::length(.x) == n_rarefied_taxa &&
              base::all(.x %in% vec_taxon_names_shared)
          )
        ),
      msg = stringr::str_c(
        "`list_rarefied_subsets` must hold subsets of `n_rarefied_taxa` ",
        "shared taxa."
      )
    )

    n_subsets <-
      base::length(list_subsets)

    # All subsets at once: one column per subset, one row per taxon pair of
    #   the subset, as linear indices into the shared matrices.
    mat_subset_positions <-
      list_subsets |>
      purrr::map(.f = ~ base::match(.x, vec_taxon_names_shared)) |>
      purrr::list_c() |>
      base::matrix(nrow = n_rarefied_taxa, ncol = n_subsets)

    mat_pair_positions <-
      base::which(
        base::upper.tri(base::diag(n_rarefied_taxa)),
        arr.ind = TRUE
      )

    mat_linear_index <-
      mat_subset_positions[mat_pair_positions[, "row"], , drop = FALSE] +
      (mat_subset_positions[mat_pair_positions[, "col"], , drop = FALSE] -
        1L) * n_shared_taxa

    mat_shared_1 <-
      mat_correlation_1[vec_taxon_names_shared, vec_taxon_names_shared]

    mat_shared_2 <-
      mat_correlation_2[vec_taxon_names_shared, vec_taxon_names_shared]

    n_pairs_subset <-
      base::nrow(mat_linear_index)

    # Ranks within each column in one call: the values lie in -1 to 1, so a
    #   step of 4 per column keeps the columns apart without reordering or
    #   merging values within a column; subtracting the rank offset of the
    #   column gives the within-column (average) ranks of stats::cor().
    vec_value_offset <-
      base::rep(
        (base::seq_len(n_subsets) - 1L) * 4,
        each = n_pairs_subset
      )

    vec_rank_offset <-
      base::rep(
        (base::seq_len(n_subsets) - 1L) * n_pairs_subset,
        each = n_pairs_subset
      )

    mat_ranks_1 <-
      base::matrix(
        data = base::rank(mat_shared_1[mat_linear_index] + vec_value_offset) -
          vec_rank_offset,
        nrow = n_pairs_subset,
        ncol = n_subsets
      )

    mat_ranks_2 <-
      base::matrix(
        data = base::rank(mat_shared_2[mat_linear_index] + vec_value_offset) -
          vec_rank_offset,
        nrow = n_pairs_subset,
        ncol = n_subsets
      )

    # Pearson correlation of the ranks per column (Spearman correlation)
    mat_centred_1 <-
      base::sweep(
        x = mat_ranks_1,
        MARGIN = 2L,
        STATS = base::colMeans(mat_ranks_1)
      )

    mat_centred_2 <-
      base::sweep(
        x = mat_ranks_2,
        MARGIN = 2L,
        STATS = base::colMeans(mat_ranks_2)
      )

    vec_similarity_subsets <-
      base::colSums(mat_centred_1 * mat_centred_2) /
      base::sqrt(
        base::colSums(mat_centred_1^2) * base::colSums(mat_centred_2^2)
      )

    # A subset without variance has no defined correlation
    vec_similarity_defined <-
      vec_similarity_subsets[base::is.finite(vec_similarity_subsets)]

    res <-
      dplyr::if_else(
        condition = base::length(vec_similarity_defined) > 0L,
        true = stats::median(vec_similarity_defined),
        false = NA_real_
      )
  }

  return(res)
}
