# Freshness ledger with one row per pattern, by default all for one store
build_test_ledger <- function(vec_patterns, vec_stores = NULL) {
  vec_store_paths <-
    if (
      base::is.null(vec_stores)
    ) {
      base::rep("Data/targets/a/pipeline", base::length(vec_patterns))
    } else {
      vec_stores
    }
  tibble::tibble(
    store_path = vec_store_paths,
    target_pattern = vec_patterns,
    reason = "reason",
    evidence = "evidence",
    owner = "owner",
    expiry_issue = "#999"
  )
}
