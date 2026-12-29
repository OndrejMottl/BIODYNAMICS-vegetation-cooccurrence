#' @title Prepare the Model Input of a Refit on a Group of Sites
#' @description
#' Keeps the selected samples of a production model input and drops the
#' taxa that are present in all or in none of them.
#' @param data_model_input
#' The production model input: a list with `data_community_to_fit` (a
#' presence/absence matrix, samples x taxa), `data_abiotic_to_fit` and
#' `data_spatial_to_fit`, in the same sample order.
#' @param vec_sample_index
#' Integer vector. The rows to keep.
#' @param mat_community
#' Presence/absence matrix that replaces the production community, with
#' the same samples and named taxa, or `NULL` (default). Used for checks
#' on invented data.
#' @return
#' The list `data_model_input` with the selected samples and taxa.
#' @details
#' The predictors keep their production values and scaling. A taxon that
#' does not vary among the kept samples holds no information about
#' associations and cannot be fitted.
#' @seealso [fit_association_site_group_model()]
#' @examples
#' \dontrun{
#' prepare_association_site_group_input(
#'   data_model_input = data_model_input,
#'   vec_sample_index = 1:100
#' )
#' }
#' @export
prepare_association_site_group_input <- function(
  data_model_input,
  vec_sample_index,
  mat_community = NULL
) {
  vec_required_elements <-
    base::c(
      "data_community_to_fit",
      "data_abiotic_to_fit",
      "data_spatial_to_fit"
    )

  assertthat::assert_that(
    base::is.list(data_model_input) &&
      base::all(vec_required_elements %in% base::names(data_model_input)),
    msg = stringr::str_c(
      "`data_model_input` must hold ",
      stringr::str_c(vec_required_elements, collapse = ", "),
      "."
    )
  )

  mat_community_production <-
    purrr::chuck(data_model_input, "data_community_to_fit")

  mat_community_all <-
    if (
      base::is.null(mat_community)
    ) {
      mat_community_production
    } else {
      mat_community
    }

  n_samples <-
    base::nrow(mat_community_production)

  assertthat::assert_that(
    base::is.matrix(mat_community_all) &&
      base::nrow(mat_community_all) == n_samples &&
      !base::is.null(base::colnames(mat_community_all)) &&
      base::all(mat_community_all %in% base::c(0, 1)),
    msg = stringr::str_c(
      "The community must be a presence/absence matrix with named taxa ",
      "and one row per sample."
    )
  )

  assertthat::assert_that(
    base::is.numeric(vec_sample_index) &&
      base::length(vec_sample_index) > 0L &&
      base::all(vec_sample_index %in% base::seq_len(n_samples)) &&
      base::anyDuplicated(vec_sample_index) == 0L,
    msg = "`vec_sample_index` must hold unique rows of the model input."
  )

  mat_community_group <-
    mat_community_all[vec_sample_index, , drop = FALSE]

  vec_n_presences <-
    base::colSums(mat_community_group)

  vec_flag_varies <-
    vec_n_presences > 0 &
    vec_n_presences < base::nrow(mat_community_group)

  if (
    base::sum(vec_flag_varies) < 2L
  ) {
    cli::cli_abort(
      "Fewer than two taxa vary among the {base::length(vec_sample_index)}
      kept samples."
    )
  }

  list_group <-
    base::list(
      data_community_to_fit = mat_community_group[,
        vec_flag_varies,
        drop = FALSE
      ],
      data_abiotic_to_fit = purrr::chuck(
        data_model_input,
        "data_abiotic_to_fit"
      )[vec_sample_index, , drop = FALSE],
      data_spatial_to_fit = purrr::chuck(
        data_model_input,
        "data_spatial_to_fit"
      )[vec_sample_index, , drop = FALSE]
    )

  list_unchanged <-
    data_model_input[
      base::setdiff(base::names(data_model_input), vec_required_elements)
    ]

  res <-
    base::c(list_group, list_unchanged)[base::names(data_model_input)]

  return(res)
}
