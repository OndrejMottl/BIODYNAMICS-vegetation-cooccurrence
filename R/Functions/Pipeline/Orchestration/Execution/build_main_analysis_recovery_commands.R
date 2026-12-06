#' @title Build PowerShell Recovery Commands for Stage Components
#' @description
#' Builds one PowerShell command per main-analysis component that reruns the
#' component on its own with the same arguments and environment variables
#' that [run_main_analysis_stage()] gives it.
#' @param data_components
#' Data frame with `component_id` and `script_path` columns and the optional
#' list-columns `arguments` (character vectors) and `environment` (named
#' character vectors), as accepted by [run_main_analysis_stage()].
#' @param r_command
#' One non-empty string that starts R with the pinned version, placed before
#' the script path.
#' @return
#' A character vector named by `component_id`, one command per component.
#' @details
#' A component without environment variables gives
#' `<r_command> <script_path> <arguments>`. Each environment variable is set
#' before the call with `$env:<NAME> = "<value>"` and removed after it with
#' `Remove-Item Env:<NAME>`, so the variable cannot leak into a later
#' command of the same PowerShell session.
#' @seealso [run_main_analysis_stage()]
#' @examples
#' \dontrun{
#' build_main_analysis_recovery_commands(
#'   data_components = tibble::tibble(
#'     component_id = "03_fit_paleo_spatial_local",
#'     script_path = "R/02_Main_analyses/03_Model_fitting/_components/x.R",
#'     environment = list(c(BIODYNAMICS_PALEO_RESOLUTION_IDS = "genus"))
#'   )
#' )
#' }
#' @export
build_main_analysis_recovery_commands <- function(
    data_components,
    r_command = "rig run -r 4.5.1") {
  assertthat::assert_that(
    base::is.data.frame(data_components),
    base::all(
      base::c("component_id", "script_path") %in%
        base::colnames(data_components)
    ),
    msg = "`data_components` needs component_id and script_path columns."
  )
  assertthat::assert_that(
    base::is.character(r_command),
    base::length(r_command) == 1L,
    !base::is.na(r_command),
    base::nzchar(r_command),
    msg = "`r_command` must be one non-empty string."
  )

  n_components <-
    base::nrow(data_components)
  list_empty_values <-
    base::rep(
      x = base::list(base::character()),
      times = n_components
    )
  list_arguments <-
    if (
      "arguments" %in% base::colnames(data_components)
    ) {
      data_components[["arguments"]]
    } else {
      list_empty_values
    }
  list_environment <-
    if (
      "environment" %in% base::colnames(data_components)
    ) {
      data_components[["environment"]]
    } else {
      list_empty_values
    }
  assertthat::assert_that(
    base::all(
      purrr::map_lgl(
        .x = list_arguments,
        .f = base::is.character
      )
    ),
    base::all(
      purrr::map_lgl(
        .x = list_environment,
        .f = ~ base::is.character(.x) &&
          (
            base::length(.x) == 0L ||
              (
                !base::is.null(base::names(.x)) &&
                  base::all(base::nzchar(base::names(.x)))
              )
          )
      )
    ),
    msg = stringr::str_c(
      "Arguments must be character vectors and environment overrides ",
      "must be named character vectors."
    )
  )

  vec_commands <-
    purrr::pmap_chr(
      .l = base::list(
        data_components[["script_path"]],
        list_arguments,
        list_environment
      ),
      .f = ~ {
        text_call <-
          stringr::str_c(
            base::c(r_command, base::as.character(..1), ..2),
            collapse = " "
          )
        # sprintf() returns character(0) for an empty environment, where
        #   str_c() would recycle the prefix into a stray command.
        vec_set <-
          base::sprintf(
            fmt = "$env:%s = \"%s\"",
            base::names(..3),
            base::unname(..3)
          )
        vec_remove <-
          base::sprintf(
            fmt = "Remove-Item Env:%s",
            base::names(..3)
          )
        stringr::str_c(
          base::c(vec_set, text_call, vec_remove),
          collapse = "; "
        )
      }
    )

  res <-
    stats::setNames(
      object = vec_commands,
      nm = base::as.character(data_components[["component_id"]])
    )

  return(res)
}
