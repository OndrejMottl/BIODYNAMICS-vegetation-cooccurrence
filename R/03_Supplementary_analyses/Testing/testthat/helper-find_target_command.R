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
