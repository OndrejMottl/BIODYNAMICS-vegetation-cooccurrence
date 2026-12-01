#' @title Select Pipeline Targets for a Subset of Resolutions
#' @description
#' Selects the targets to request from a pipeline whose per-resolution
#' targets are mapped with a resolution suffix, so that a run builds the
#' selected resolutions and every shared target they or the pipeline's
#' shared end points need, but nothing that only the other resolutions
#' need.
#' @param data_network_edges
#' A data frame with character columns `from` and `to`, one row per
#' dependency between targets (as `targets::tar_network()$edges` with
#' `targets_only = TRUE`).
#' @param vec_target_names
#' Character vector of every target name in the pipeline (as the `name`
#' column of `targets::tar_network()$vertices` or of
#' `targets::tar_manifest()`).
#' @param vec_resolution_ids
#' Character vector of the resolution IDs to build; a non-empty subset of
#' `vec_all_resolution_ids`.
#' @param vec_all_resolution_ids
#' Character vector of every resolution ID mapped in the pipeline. A
#' per-resolution target name ends in `_<resolution_id>`.
#' @param vec_excluded_target_names
#' Character vector of further targets to leave out together with every
#' target downstream of them, for inputs that must not be read in this run.
#' Names absent from `vec_target_names` are ignored. Defaults to none.
#' @return
#' A character vector of target names, in the order of `vec_target_names`.
#' @details
#' A target is left out when it belongs to an unselected resolution (its
#' name ends in `_<resolution_id>`) or is named in
#' `vec_excluded_target_names`, when it depends on such a target, or, unless
#' it belongs to a selected resolution, when every target downstream of it
#' is left out. All other targets are kept, including shared end points that
#' no resolution depends on, such as validation flags and provenance
#' records. Passing the result to `targets::tar_make(names = ...)` builds
#' them and their upstream targets. The function stops if a target of a
#' selected resolution depends on a left-out target, because the selected
#' resolutions could then not be built.
#' @export
select_pipeline_target_names_for_resolutions <- function(
    data_network_edges = NULL,
    vec_target_names = NULL,
    vec_resolution_ids = NULL,
    vec_all_resolution_ids = NULL,
    vec_excluded_target_names = base::character()) {
  assertthat::assert_that(
    base::is.data.frame(data_network_edges),
    base::all(base::c("from", "to") %in% base::colnames(data_network_edges)),
    msg = "data_network_edges must be a data frame with from and to columns."
  )
  assertthat::assert_that(
    base::is.character(vec_target_names),
    base::length(vec_target_names) > 0L,
    base::all(!base::is.na(vec_target_names)),
    !base::anyDuplicated(vec_target_names),
    msg = "vec_target_names must be unique non-missing target names."
  )
  assertthat::assert_that(
    base::is.character(vec_all_resolution_ids),
    base::length(vec_all_resolution_ids) > 0L,
    base::all(!base::is.na(vec_all_resolution_ids)),
    base::all(base::nzchar(vec_all_resolution_ids)),
    !base::anyDuplicated(vec_all_resolution_ids),
    msg = "vec_all_resolution_ids must be unique non-empty IDs."
  )
  assertthat::assert_that(
    base::is.character(vec_resolution_ids),
    base::length(vec_resolution_ids) > 0L,
    base::all(vec_resolution_ids %in% vec_all_resolution_ids),
    !base::anyDuplicated(vec_resolution_ids),
    msg = stringr::str_c(
      "vec_resolution_ids must be a unique non-empty subset of ",
      "vec_all_resolution_ids."
    )
  )
  assertthat::assert_that(
    base::is.character(vec_excluded_target_names),
    base::all(!base::is.na(vec_excluded_target_names)),
    msg = "vec_excluded_target_names must be a character vector of names."
  )

  data_edges <-
    data_network_edges |>
    dplyr::filter(
      .data[["from"]] %in% vec_target_names,
      .data[["to"]] %in% vec_target_names
    )

  vec_unselected_ids <-
    base::setdiff(vec_all_resolution_ids, vec_resolution_ids)

  # Targets of the selected resolutions, matched by the tar_map() suffix
  vec_selected <-
    vec_target_names[
      stringr::str_detect(
        vec_target_names,
        stringr::str_c(
          "_(?:", stringr::str_c(vec_resolution_ids, collapse = "|"), ")$"
        )
      )
    ]

  # Targets of the unselected resolutions and the named exclusions
  vec_excluded <-
    base::intersect(vec_target_names, vec_excluded_target_names)
  if (
    base::length(vec_unselected_ids) > 0L
  ) {
    vec_excluded <-
      base::union(
        vec_excluded,
        vec_target_names[
          stringr::str_detect(
            vec_target_names,
            stringr::str_c(
              "_(?:", stringr::str_c(vec_unselected_ids, collapse = "|"), ")$"
            )
          )
        ]
      )
  }

  if (
    base::length(vec_excluded) == 0L
  ) {
    return(vec_target_names)
  }

  # Add everything downstream of them, so no requested target pulls an
  #   excluded target back in through its dependencies
  vec_frontier <- vec_excluded
  while (
    base::length(vec_frontier) > 0L
  ) {
    vec_downstream <-
      data_edges |>
      dplyr::filter(.data[["from"]] %in% vec_frontier) |>
      dplyr::pull("to") |>
      base::unique()
    vec_frontier <-
      base::setdiff(vec_downstream, vec_excluded)
    vec_excluded <-
      base::c(vec_excluded, vec_frontier)
  }

  vec_selected_excluded <-
    base::intersect(vec_selected, vec_excluded)
  if (
    base::length(vec_selected_excluded) > 0L
  ) {
    cli::cli_abort(
      base::c(
        "Targets of the selected resolutions depend on excluded targets.",
        "x" = "{.val {vec_selected_excluded}}"
      )
    )
  }

  # Add other upstream targets whose every downstream target is excluded,
  #   repeating until nothing changes
  flag_changed <- TRUE
  while (
    flag_changed
  ) {
    vec_only_feeding_excluded <-
      data_edges |>
      dplyr::filter(
        !.data[["from"]] %in% vec_excluded,
        !.data[["from"]] %in% vec_selected
      ) |>
      dplyr::summarise(
        flag_only_excluded = base::all(.data[["to"]] %in% vec_excluded),
        .by = "from"
      ) |>
      dplyr::filter(.data[["flag_only_excluded"]]) |>
      dplyr::pull("from")
    flag_changed <-
      base::length(vec_only_feeding_excluded) > 0L
    vec_excluded <-
      base::c(vec_excluded, vec_only_feeding_excluded)
  }

  res <-
    vec_target_names[!vec_target_names %in% vec_excluded]

  return(res)
}
