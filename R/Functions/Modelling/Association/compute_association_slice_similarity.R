#' @title Compare the Associations of All Pairs of Slices
#' @description
#' Correlates the associations of every slice in one group of sites with
#' those of every slice in the other group, and averages over divisions of
#' the sites.
#' @param list_group_1,list_group_2
#' Lists with one matrix per division, from
#' [build_association_slice_matrix()]: pairs of taxa in rows, slices in
#' columns. Both lists hold the divisions, pairs and slices in the same
#' order.
#' @param comparison
#' `"between_groups"` (default) compares slices of different groups;
#' `"within_groups"` compares slices of the same group, for reference
#' only, because they share their sites.
#' @param method
#' `"pearson"` (default) or `"spearman"`.
#' @return
#' A symmetric matrix, slices x slices. Between groups, the diagonal is
#' the agreement of the two groups about the same slice.
#' @details
#' Each pair of slices uses the taxa that both hold. Between groups, a
#' pair has two values (older slice in the first or in the second group),
#' which are averaged. Slices of one group share chance patterns of their
#' sites, which makes slices close in time look alike; slices of different
#' groups share no site (see [build_association_site_groups()]).
#' @seealso [fit_association_change_speed()],
#'   [compute_association_similarity_retained()]
#' @examples
#' \dontrun{
#' compute_association_slice_similarity(
#'   list_group_1 = list_group_1,
#'   list_group_2 = list_group_2
#' )
#' }
#' @export
compute_association_slice_similarity <- function(
  list_group_1,
  list_group_2,
  comparison = base::c("between_groups", "within_groups"),
  method = base::c("pearson", "spearman")
) {
  comparison_selected <-
    base::match.arg(comparison)

  method_selected <-
    base::match.arg(method)

  assertthat::assert_that(
    base::is.list(list_group_1),
    base::is.list(list_group_2),
    base::length(list_group_1) > 0L,
    base::length(list_group_1) == base::length(list_group_2),
    msg = "Both groups must be lists with one matrix per division."
  )

  vec_flag_same_shape <-
    purrr::map2_lgl(
      .x = list_group_1,
      .y = list_group_2,
      .f = ~ base::is.matrix(.x) &&
        base::is.matrix(.y) &&
        base::identical(base::dim(.x), base::dim(.y)) &&
        base::identical(base::colnames(.x), base::colnames(.y))
    )

  assertthat::assert_that(
    base::all(vec_flag_same_shape),
    msg = "The matrices of a division must hold the same pairs and slices."
  )

  list_similarity <-
    purrr::map2(
      .x = list_group_1,
      .y = list_group_2,
      .f = ~ {
        mat_similarity <-
          if (
            comparison_selected == "between_groups"
          ) {
            stats::cor(
              x = .x,
              y = .y,
              use = "pairwise.complete.obs",
              method = method_selected
            )
          } else {
            (
              stats::cor(
                x = .x,
                use = "pairwise.complete.obs",
                method = method_selected
              ) +
                stats::cor(
                  x = .y,
                  use = "pairwise.complete.obs",
                  method = method_selected
                )
            ) /
              2
          }

        (mat_similarity + base::t(mat_similarity)) / 2
      }
    )

  res <-
    purrr::reduce(.x = list_similarity, .f = `+`) /
    base::length(list_similarity)

  return(res)
}
