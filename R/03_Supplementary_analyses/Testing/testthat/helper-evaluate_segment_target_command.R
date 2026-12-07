# Evaluates the command of the target `target_name` in the pipe segment
#   file `segment_file` with the upstream targets given in `list_inputs`,
#   so a test runs the exact command the pipeline would run
evaluate_segment_target_command <- function(
    segment_file,
    target_name,
    list_inputs) {
  environment_command <-
    base::list2env(
      list_inputs,
      parent = base::globalenv()
    )

  res <-
    base::eval(
      select_segment_target_command(
        segment_file = segment_file,
        target_name = target_name
      ),
      envir = environment_command
    )

  return(res)
}
