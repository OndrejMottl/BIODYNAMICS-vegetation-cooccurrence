# Returns the command of the target `target_name` in the pipe segment file
#   `segment_file` (relative to R/Pipelines/_pipes/), read without
#   sourcing the segment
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
