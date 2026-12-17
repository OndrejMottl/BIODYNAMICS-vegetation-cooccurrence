#' @title Filter Targets Excluding Named Targets
#' @description
#' Removes the named target definitions from a pipe-segment list, so that a
#' pipeline can supply its own definition of a target under the same name
#' without changing the shared segment used by other pipelines.
#' @param list_targets
#' A flat list of `{targets}` target definitions (objects of class
#' `tar_target`), as defined by a pipe segment.
#' @param vec_target_names
#' Character vector of target names to remove. Every name must be defined
#' in `list_targets`.
#' @return
#' The list of target definitions without the named targets, in the original
#' order.
#' @details
#' Aborts when a name is not defined in `list_targets`, so a renamed target
#' cannot silently leave two definitions in a pipeline.
#' @examples
#' \dontrun{
#' filter_targets_excluding_names(
#'   list_targets = pipe_segment_model_cross_validation_execution,
#'   vec_target_names = "data_sjsdm_tuning_branch_work_items"
#' )
#' }
#' @export
filter_targets_excluding_names <- function(
    list_targets = NULL,
    vec_target_names = NULL) {
  assertthat::assert_that(
    base::is.list(list_targets),
    base::all(
      list_targets |>
        purrr::map_lgl(
          .f = ~ base::inherits(
            x = .x,
            what = "tar_target"
          )
        )
    ),
    msg = "`list_targets` must be a flat list of target definitions."
  )

  assertthat::assert_that(
    base::is.character(vec_target_names),
    base::length(vec_target_names) > 0L,
    !base::anyNA(vec_target_names),
    msg = "`vec_target_names` must be a non-empty character vector."
  )

  vec_defined_names <-
    list_targets |>
    purrr::map_chr(
      .f = ~ purrr::chuck(.x, "settings", "name")
    )

  vec_missing_names <-
    base::setdiff(
      x = vec_target_names,
      y = vec_defined_names
    )

  if (
    base::length(vec_missing_names) > 0L
  ) {
    cli::cli_abort(
      base::c(
        "Targets to exclude are not defined in the segment.",
        "x" = "Not defined: {.val {vec_missing_names}}."
      )
    )
  }

  res_targets <-
    list_targets[!vec_defined_names %in% vec_target_names]

  return(res_targets)
}
