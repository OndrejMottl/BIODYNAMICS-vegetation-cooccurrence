# Returns the command string of the target `target_name` in a list of
#   target objects
select_target_command_string <- function(list_targets, target_name) {
  res_command_string <-
    list_targets |>
    purrr::detect(
      .f = ~ .x[["settings"]][["name"]] == target_name
    ) |>
    purrr::chuck("command", "string")

  return(res_command_string)
}
