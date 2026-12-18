# Network edges of the model chain in build_test_manifest()
build_test_edges <- function() {
  tibble::tibble(
    from = base::c("config_input", "data_raw", "mod_fit"),
    to = base::c("data_raw", "mod_fit", "list_partition")
  )
}
