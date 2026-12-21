# Runs the configuration generation on a fixture built by
#   build_configuration_generation_fixture(), writing below its output
#   folder; returns the data frame of generated profiles
run_configuration_generation_on_fixture <- function(
  path_fixture_root
) {
  res <-
    run_configuration_generation(
      path_manifest = base::file.path(
        path_fixture_root,
        "Configuration",
        "manifest.yml"
      ),
      path_source_root = path_fixture_root,
      path_destination_root = base::file.path(
        path_fixture_root,
        "output"
      )
    )

  return(res)
}
