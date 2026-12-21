# Temporary copy of the tracked configuration sources and semantic
#   reference, with a minimal spatial grid, removed when the calling test
#   ends; returns the path of the copy
build_configuration_generation_fixture <- function() {
  path_fixture_root <-
    base::tempfile(pattern = "configuration-test-")

  base::dir.create(
    path = path_fixture_root,
    recursive = TRUE
  )

  withr::defer(
    base::unlink(
      x = path_fixture_root,
      recursive = TRUE,
      force = TRUE
    ),
    envir = base::parent.frame()
  )

  fs::dir_copy(
    path = here::here("Configuration"),
    new_path = base::file.path(
      path_fixture_root,
      "Configuration"
    )
  )

  path_reference_directory <-
    base::file.path(
      path_fixture_root,
      "Documentation",
      "Implementation_inventories",
      "Configuration"
    )

  fs::dir_create(path_reference_directory)
  fs::file_copy(
    path = here::here(
      "Documentation/Implementation_inventories/Configuration",
      "configuration_profile_reference_v1.rds"
    ),
    new_path = base::file.path(
      path_reference_directory,
      "configuration_profile_reference_v1.rds"
    )
  )

  fs::dir_create(base::file.path(path_fixture_root, "Data", "Input"))
  readr::write_csv(
    x = tibble::tibble(
      scale_id = base::c("europe", "america", "asia"),
      scale = "continental",
      continent_id = base::c("europe", "america", "asia")
    ),
    file = base::file.path(path_fixture_root, "Data/Input/spatial_grid.csv")
  )

  return(path_fixture_root)
}
