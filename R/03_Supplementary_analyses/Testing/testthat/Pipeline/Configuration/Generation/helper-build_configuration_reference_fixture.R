# Semantic reference of two small profiles (p1, p2) with their hashes
build_configuration_reference_fixture <- function() {
  list_profiles <-
    base::list(
      p1 = base::list(a = 1, m = base::list(flag = TRUE)),
      p2 = base::list(a = 2, m = base::list(flag = TRUE))
    )

  res <-
    base::list(
      reference_version = 1L,
      profile_ids = base::c("p1", "p2"),
      semantic_hashes = list_profiles |>
        purrr::map_chr(.f = ~ digest::digest(object = .x, algo = "sha256")),
      aggregate_semantic_sha256 = digest::digest(
        object = list_profiles,
        algo = "sha256"
      ),
      resolved_profiles = list_profiles
    )

  return(res)
}
