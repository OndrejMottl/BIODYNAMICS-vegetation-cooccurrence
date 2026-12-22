#' @title Summarise the Coverage of Nested-Extent Association Comparisons
#' @description
#' Counts, per continent and tier transition, how many spatial units could
#' enter the nested-extent comparison of residual association matrices:
#' a local unit against its own region and the other regions of its
#' continent, and a regional unit against its own continent and the other
#' continent. A unit is testable when it can be compared with its parent
#' and with at least one non-parent.
#' @param data_records
#' A data frame with one row per available model and the columns
#' `unit_id`, `tier` (`"local"`, `"regional"` or `"continental"`),
#' `continent_id`, `vec_taxon_names` (a list column) and `n_taxa`.
#' @param data_grid
#' A data frame of the spatial grid with `scale_id` (the unit) and
#' `parent_id` (its parent unit; for a regional unit, its continent).
#' @param min_shared_taxa
#' Positive integer. Two matrices are comparable when they share at least
#' this many taxa. Default `10L`.
#' @param max_taxa_ratio
#' Number of at least 1. A comparable pair is also within the size ratio
#' when the larger matrix has at most this many times the taxa of the
#' smaller. Default `2`.
#' @return
#' A tibble with one row per continent and transition and the columns
#' `continent_id`, `transition` (`"local_to_regional"` or
#' `"regional_to_continental"`), `n_units`, `n_units_parent_available`,
#' `n_units_parent_comparable`, `n_units_testable`, `n_pairs_comparable`,
#' and the same three counts restricted to pairs within the size ratio
#' (`n_units_parent_comparable_ratio`, `n_units_testable_ratio`,
#' `n_pairs_comparable_ratio`).
#' @details
#' The non-parents of a local unit are the other regional units of its
#' continent; those of a regional unit are the continental units of the
#' other continents. Only units in `data_records` count, so the coverage
#' reflects which models are available. A unit whose parent is not in
#' `data_records` counts in `n_units` only.
#' @seealso [build_association_recovery_record_set()]
#' @examples
#' \dontrun{
#' summarise_association_nested_coverage(
#'   data_records = data_spatial_records,
#'   data_grid = readr::read_csv("Data/Input/spatial_grid.csv")
#' )
#' }
#' @export
summarise_association_nested_coverage <- function(
  data_records,
  data_grid,
  min_shared_taxa = 10L,
  max_taxa_ratio = 2
) {
  vec_record_columns <-
    base::c("unit_id", "tier", "continent_id", "vec_taxon_names", "n_taxa")

  assertthat::assert_that(
    base::is.data.frame(data_records) &&
      base::all(vec_record_columns %in% base::names(data_records)),
    msg = stringr::str_c(
      "`data_records` must be a data frame with the columns ",
      stringr::str_c(vec_record_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::is.data.frame(data_grid) &&
      base::all(base::c("scale_id", "parent_id") %in% base::names(data_grid)),
    msg = "`data_grid` must be a data frame with `scale_id` and `parent_id`."
  )

  assertthat::assert_that(
    base::is.numeric(min_shared_taxa) &&
      base::length(min_shared_taxa) == 1L &&
      !base::is.na(min_shared_taxa) &&
      min_shared_taxa >= 1,
    msg = "`min_shared_taxa` must be one number of at least 1."
  )

  assertthat::assert_that(
    base::is.numeric(max_taxa_ratio) &&
      base::length(max_taxa_ratio) == 1L &&
      !base::is.na(max_taxa_ratio) &&
      max_taxa_ratio >= 1,
    msg = "`max_taxa_ratio` must be one number of at least 1."
  )

  assertthat::assert_that(
    base::anyDuplicated(dplyr::pull(data_records, "unit_id")) == 0L,
    msg = "Every unit must appear in `data_records` once."
  )

  data_units <-
    data_records |>
    tibble::as_tibble() |>
    dplyr::select(dplyr::all_of(vec_record_columns)) |>
    dplyr::left_join(
      data_grid |>
        dplyr::select(unit_id = "scale_id", "parent_id") |>
        dplyr::distinct(),
      by = dplyr::join_by("unit_id"),
      relationship = "many-to-one"
    )

  # Every child unit against every unit of the next tier that could be its
  #   parent or a non-parent: for a local unit the regional units of its
  #   continent, for a regional unit every continental unit.
  data_candidates <-
    data_units |>
    dplyr::filter(.data[["tier"]] %in% base::c("regional", "continental")) |>
    dplyr::select(
      candidate_id = "unit_id",
      candidate_tier = "tier",
      candidate_continent_id = "continent_id",
      candidate_taxa = "vec_taxon_names",
      candidate_n_taxa = "n_taxa"
    )

  data_children <-
    data_units |>
    dplyr::filter(.data[["tier"]] %in% base::c("local", "regional")) |>
    dplyr::mutate(
      transition = dplyr::if_else(
        condition = .data[["tier"]] == "local",
        true = "local_to_regional",
        false = "regional_to_continental"
      ),
      parent_tier = dplyr::if_else(
        condition = .data[["tier"]] == "local",
        true = "regional",
        false = "continental"
      ),
      flag_parent_available = .data[["parent_id"]] %in%
        dplyr::pull(data_candidates, "candidate_id")
    )

  data_pairs <-
    data_children |>
    dplyr::inner_join(
      data_candidates,
      by = dplyr::join_by("parent_tier" == "candidate_tier"),
      relationship = "many-to-many"
    ) |>
    dplyr::filter(
      .data[["parent_tier"]] == "continental" |
        .data[["continent_id"]] == .data[["candidate_continent_id"]]
    ) |>
    dplyr::mutate(
      flag_parent = .data[["candidate_id"]] == .data[["parent_id"]] &
        !base::is.na(.data[["parent_id"]]),
      n_shared_taxa = purrr::map2_int(
        .x = .data[["vec_taxon_names"]],
        .y = .data[["candidate_taxa"]],
        .f = ~ base::length(base::intersect(.x, .y))
      ),
      flag_comparable = .data[["n_shared_taxa"]] >= min_shared_taxa,
      flag_within_ratio = base::pmax(
        .data[["n_taxa"]],
        .data[["candidate_n_taxa"]]
      ) <=
        max_taxa_ratio *
          base::pmin(.data[["n_taxa"]], .data[["candidate_n_taxa"]]),
      flag_comparable_ratio = .data[["flag_comparable"]] &
        .data[["flag_within_ratio"]]
    )

  data_unit_flags <-
    data_pairs |>
    dplyr::summarise(
      flag_parent_comparable = base::any(
        .data[["flag_parent"]] & .data[["flag_comparable"]]
      ),
      flag_other_comparable = base::any(
        !.data[["flag_parent"]] & .data[["flag_comparable"]]
      ),
      n_pairs_comparable = base::sum(.data[["flag_comparable"]]),
      flag_parent_comparable_ratio = base::any(
        .data[["flag_parent"]] & .data[["flag_comparable_ratio"]]
      ),
      flag_other_comparable_ratio = base::any(
        !.data[["flag_parent"]] & .data[["flag_comparable_ratio"]]
      ),
      n_pairs_comparable_ratio = base::sum(.data[["flag_comparable_ratio"]]),
      .by = "unit_id"
    )

  res <-
    data_children |>
    dplyr::select(
      "unit_id",
      "continent_id",
      "transition",
      "flag_parent_available"
    ) |>
    dplyr::left_join(
      data_unit_flags,
      by = dplyr::join_by("unit_id"),
      relationship = "one-to-one"
    ) |>
    dplyr::mutate(
      dplyr::across(
        .cols = dplyr::starts_with("flag_"),
        .fns = ~ dplyr::coalesce(.x, FALSE)
      ),
      dplyr::across(
        .cols = dplyr::starts_with("n_pairs_"),
        .fns = ~ dplyr::coalesce(.x, 0L)
      )
    ) |>
    dplyr::summarise(
      n_units = dplyr::n(),
      n_units_parent_available = base::sum(.data[["flag_parent_available"]]),
      n_units_parent_comparable = base::sum(.data[["flag_parent_comparable"]]),
      n_units_testable = base::sum(
        .data[["flag_parent_comparable"]] & .data[["flag_other_comparable"]]
      ),
      n_pairs_comparable = base::sum(.data[["n_pairs_comparable"]]),
      n_units_parent_comparable_ratio = base::sum(
        .data[["flag_parent_comparable_ratio"]]
      ),
      n_units_testable_ratio = base::sum(
        .data[["flag_parent_comparable_ratio"]] &
          .data[["flag_other_comparable_ratio"]]
      ),
      n_pairs_comparable_ratio = base::sum(
        .data[["n_pairs_comparable_ratio"]]
      ),
      .by = base::c("continent_id", "transition")
    ) |>
    dplyr::mutate(
      dplyr::across(
        .cols = dplyr::starts_with("n_"),
        .fns = base::as.integer
      )
    ) |>
    dplyr::arrange(.data[["continent_id"]], .data[["transition"]])

  return(res)
}
