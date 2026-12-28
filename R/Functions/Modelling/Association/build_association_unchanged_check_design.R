#' @title Build the Design of the Check on Unchanged Associations
#' @description
#' Repeats the refits on groups of sites once per invented data set, each
#' data set with one division of the sites.
#' @param data_design
#' The design from [build_association_site_group_design()], for one split
#' type.
#' @param n_data_sets
#' Positive integer. The number of invented data sets per continent.
#' @param vec_seed_offsets
#' Named integer vector: per continent, the number that is added to the
#' index of the data set to give its seed.
#' @return
#' The rows of `data_design` without a region left out, one per data set,
#' slice and group, with the columns `data_set` and `seed_data_set`. The
#' divisions are used in turn.
#' @seealso [build_association_unchanged_communities()]
#' @examples
#' \dontrun{
#' build_association_unchanged_check_design(
#'   data_design = data_design,
#'   n_data_sets = 10L,
#'   vec_seed_offsets = c(europe = 5100L, america = 5200L)
#' )
#' }
#' @export
build_association_unchanged_check_design <- function(
  data_design,
  n_data_sets,
  vec_seed_offsets
) {
  vec_required_columns <-
    base::c(
      "replicate_id",
      "replicate_type",
      "continent_id",
      "split_type",
      "division",
      "region_left_out"
    )

  assertthat::assert_that(
    base::is.data.frame(data_design) &&
      base::all(vec_required_columns %in% base::names(data_design)),
    dplyr::n_distinct(dplyr::pull(data_design, "split_type")) == 1L,
    msg = stringr::str_c(
      "`data_design` must hold one split type and the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    assertthat::is.count(n_data_sets),
    msg = "`n_data_sets` must be one positive integer."
  )

  assertthat::assert_that(
    base::is.numeric(vec_seed_offsets),
    base::all(
      dplyr::pull(data_design, "continent_id") %in%
        base::names(vec_seed_offsets)
    ),
    msg = "`vec_seed_offsets` must name every continent of the design."
  )

  n_divisions <-
    base::max(dplyr::pull(data_design, "division"))

  res <-
    tibble::tibble(data_set = base::seq_len(n_data_sets)) |>
    dplyr::mutate(
      division = (.data[["data_set"]] - 1L) %% n_divisions + 1L
    ) |>
    dplyr::inner_join(
      dplyr::filter(data_design, base::is.na(.data[["region_left_out"]])),
      by = dplyr::join_by("division"),
      relationship = "many-to-many"
    ) |>
    dplyr::mutate(
      seed_data_set = base::as.integer(
        vec_seed_offsets[.data[["continent_id"]]] + .data[["data_set"]]
      ),
      replicate_id = stringr::str_c(
        .data[["replicate_id"]],
        "__unchanged_",
        .data[["data_set"]]
      ),
      replicate_type = "unchanged_associations"
    ) |>
    dplyr::relocate("replicate_id")

  return(res)
}
