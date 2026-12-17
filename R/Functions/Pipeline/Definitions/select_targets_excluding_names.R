#' @title Select Targets Excluding Named Targets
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
#' select_targets_excluding_names(
#'   list_targets = pipe_segment_model_cross_validation_execution,
#'   vec_target_names = "data_sjsdm_tuning_branch_work_items"
#' )
#' }
#' @export
select_targets_excluding_names <- function(
    list_targets = NULL,
    vec_target_names = NULL) {
  assertthat::assert_that(
    base::is.list(list_targets),
    base::all(
      purrr::map_lgl(
        .x = list_targets,
        .f = ~ base::inherits(.x, "tar_target")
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
    purrr::map_chr(
      .x = list_targets,
      .f = ~ purrr::chuck(.x, "settings", "name")
    )

  vec_missing_names <-
    base::setdiff(vec_target_names, vec_defined_names)

  if (
    base::length(vec_missing_names) > 0L
  ) {
    cli::cli_abort(
      c(
        "Targets to exclude are not defined in the segment.",
        "x" = "Not defined: {.val {vec_missing_names}}."
      )
    )
  }

  res_targets <-
    list_targets[!vec_defined_names %in% vec_target_names]

  return(res_targets)
}
