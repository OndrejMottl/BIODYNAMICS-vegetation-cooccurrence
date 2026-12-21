# Reference-changes table declaring one change per profile_id and
#   key_path, as the changes file of the generator holds them
build_configuration_declared_changes_fixture <- function(
  profile_id,
  key_path
) {
  res <-
    tibble::tibble(
      change_id = stringr::str_c("change_", base::seq_along(profile_id)),
      profile_id = profile_id,
      key_path = key_path,
      issue = "#1",
      rationale = "test"
    )

  return(res)
}
