# Pipeline manifest of a small model chain with two always-cued targets
build_test_manifest <- function() {
  tibble::tibble(
    name = base::c(
      "config_input",
      "data_raw",
      "mod_fit",
      "list_partition",
      "data_progress"
    ),
    command = base::c(
      "1L",
      "stop('do not execute')",
      "data_raw",
      "mod_fit",
      "Sys.time()"
    ),
    cue_mode = base::c("always", "thorough", "thorough", "thorough", "always")
  )
}
