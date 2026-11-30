# Helpers to read target commands from pipe segment files without
#   sourcing them, so that tests evaluate the exact command a pipeline
#   would run


# Returns the command of the first target call named `target_name` within
#   a parsed expression, or NULL
find_target_command <- function(expression_current, target_name) {
  if (
    !base::is.call(expression_current)
  ) {
    return(NULL)
  }

  list_arguments <-
    base::as.list(expression_current)

  if (
    base::identical(list_arguments[["name"]], target_name)
  ) {
    return(list_arguments[["command"]])
  }

  res_command <-
    list_arguments |>
    purrr::map(
      .f = ~ find_target_command(
        expression_current = .x,
        target_name = target_name
      )
    ) |>
    purrr::compact() |>
    purrr::pluck(1L)

  return(res_command)
}

# The command of the target `target_name` in the pipe segment file
#   `segment_file` (relative to R/Pipelines/_pipes/)
select_segment_target_command <- function(segment_file, target_name) {
  list_expressions <-
    base::parse(
      file = here::here("R/Pipelines/_pipes", segment_file)
    )

  res_command <-
    find_target_command(
      expression_current = base::as.call(
        base::c(base::as.name("{"), base::as.list(list_expressions))
      ),
      target_name = target_name
    )

  return(res_command)
}
