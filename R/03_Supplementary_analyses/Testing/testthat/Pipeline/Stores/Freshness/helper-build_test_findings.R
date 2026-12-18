# Freshness findings of one store: two blocking outdated model targets and
#   one informational always-cued target
build_test_findings <- function() {
  tibble::tibble(
    store_path = "/abs/Data/targets/a/pipeline",
    store_path_relative = "Data/targets/a/pipeline",
    target_name = base::c(
      "list_jsdm_variance_partition_genus",
      "mod_jsdm_genus",
      "data_progress"
    ),
    finding_type = base::c(
      "outdated",
      "outdated",
      "always_cued_not_evaluated"
    ),
    flag_blocking = base::c(TRUE, TRUE, FALSE),
    detail = NA_character_
  )
}
