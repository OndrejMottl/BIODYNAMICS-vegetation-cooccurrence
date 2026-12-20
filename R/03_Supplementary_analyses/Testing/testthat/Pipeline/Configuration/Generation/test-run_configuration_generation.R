make_configuration_test_fixture <- function() {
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

run_configuration_test_fixture <- function(path_fixture_root) {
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
}

testthat::test_that(
  "configuration generation reproduces the tracked source contract",
  {
    path_fixture_root <-
      make_configuration_test_fixture()

    data_profiles <-
      run_configuration_test_fixture(path_fixture_root)

    testthat::expect_identical(base::nrow(data_profiles), 28L)
    testthat::expect_true(
      base::file.exists(
        base::file.path(
          path_fixture_root,
          "output",
          "config.yml"
        )
      )
    )
    testthat::expect_true(
      base::file.exists(
        base::file.path(
          path_fixture_root,
          "output",
          "Configuration",
          "Generated",
          "profile_catalog.md"
        )
      )
    )

    vec_artifact_paths <-
      base::c(
        "config.yml",
        "Configuration/Generated/profile_catalog.md"
      )

    for (
      path_artifact in vec_artifact_paths
    ) {
      path_generated <-
        base::file.path(
          path_fixture_root,
          "output",
          path_artifact
        )
      path_tracked <-
        here::here(path_artifact)

      testthat::expect_identical(
        base::readBin(
          con = path_generated,
          what = "raw",
          n = base::file.info(path_generated)[["size"]]
        ),
        base::readBin(
          con = path_tracked,
          what = "raw",
          n = base::file.info(path_tracked)[["size"]]
        ),
        info = path_artifact
      )
    }
  }
)

testthat::test_that(
  "configuration generation rejects unlisted fragments",
  {
    path_fixture_root <-
      make_configuration_test_fixture()

    base::writeLines(
      base::c(
        "unexpected_profile:",
        "  inherits: default"
      ),
      con = base::file.path(
        path_fixture_root,
        "Configuration",
        "unexpected.yml"
      )
    )

    testthat::expect_error(
      run_configuration_test_fixture(path_fixture_root),
      "absent from the manifest"
    )
  }
)

testthat::test_that(
  "configuration generation rejects duplicate nested keys",
  {
    path_fixture_root <-
      make_configuration_test_fixture()

    path_fragment <-
      base::file.path(
        path_fixture_root,
        "Configuration",
        "Defaults",
        "default.yml"
      )

    base::writeLines(
      base::c(
        base::readLines(path_fragment, warn = FALSE),
        "  target_store: duplicate"
      ),
      con = path_fragment
    )

    testthat::expect_error(
      run_configuration_test_fixture(path_fixture_root),
      "Duplicate YAML key"
    )
  }
)

testthat::test_that(
  "configuration generation rejects duplicate profile declarations",
  {
    path_fixture_root <-
      make_configuration_test_fixture()

    path_fragment <-
      base::file.path(
        path_fixture_root,
        "Configuration",
        "Profiles",
        "References",
        "traits.yml"
      )

    base::writeLines(
      base::c(
        base::readLines(path_fragment, warn = FALSE),
        "",
        "default:",
        "  inherits: project_traits_reference"
      ),
      con = path_fragment
    )

    testthat::expect_error(
      run_configuration_test_fixture(path_fixture_root),
      "declared in multiple fragments"
    )
  }
)

testthat::test_that(
  "configuration generation rejects incomplete metadata",
  {
    path_fixture_root <-
      make_configuration_test_fixture()

    path_fragment <-
      base::file.path(
        path_fixture_root,
        "Configuration",
        "Profiles",
        "References",
        "traits.yml"
      )

    vec_lines <-
      base::readLines(path_fragment, warn = FALSE)

    base::writeLines(
      vec_lines[
        !stringr::str_detect(
          vec_lines,
          "^[ ]+role: reference$"
        )
      ],
      con = path_fragment
    )

    testthat::expect_error(
      run_configuration_test_fixture(path_fixture_root),
      "incomplete metadata"
    )
  }
)

testthat::test_that(
  "configuration generation rejects unknown inheritance parents",
  {
    path_fixture_root <-
      make_configuration_test_fixture()

    path_fragment <-
      base::file.path(
        path_fixture_root,
        "Configuration",
        "Profiles",
        "References",
        "cross_validation.yml"
      )

    vec_lines <-
      base::readLines(path_fragment, warn = FALSE)

    base::writeLines(
      base::sub(
        pattern = "inherits: project_cz_paleo$",
        replacement = "inherits: missing_parent",
        x = vec_lines
      ),
      con = path_fragment
    )

    testthat::expect_error(
      run_configuration_test_fixture(path_fixture_root),
      "unknown parent"
    )
  }
)

testthat::test_that(
  "configuration generation rejects inheritance cycles",
  {
    path_fixture_root <-
      make_configuration_test_fixture()

    path_fragment <-
      base::file.path(
        path_fixture_root,
        "Configuration",
        "Profiles",
        "References",
        "cross_validation.yml"
      )

    vec_lines <-
      base::readLines(path_fragment, warn = FALSE)

    base::writeLines(
      base::sub(
        pattern = "inherits: project_cz_paleo$",
        replacement =
          "inherits: project_cz_paleo_cv_reference_gpu",
        x = vec_lines
      ),
      con = path_fragment
    )

    testthat::expect_error(
      run_configuration_test_fixture(path_fixture_root),
      "Inheritance cycle"
    )
  }
)

testthat::test_that(
  "configuration generation enforces inheritance depth",
  {
    path_fixture_root <-
      make_configuration_test_fixture()

    path_manifest <-
      base::file.path(
        path_fixture_root,
        "Configuration",
        "manifest.yml"
      )

    vec_lines <-
      base::readLines(path_manifest, warn = FALSE)

    base::writeLines(
      base::sub(
        pattern = "maximum_inheritance_depth: 4$",
        replacement = "maximum_inheritance_depth: 1",
        x = vec_lines
      ),
      con = path_manifest
    )

    testthat::expect_error(
      run_configuration_test_fixture(path_fixture_root),
      "exceeds the maximum\\s+inheritance depth"
    )
  }
)

testthat::test_that(
  "configuration generation rejects semantic drift",
  {
    path_fixture_root <-
      make_configuration_test_fixture()

    path_fragment <-
      base::file.path(
        path_fixture_root,
        "Configuration",
        "Profiles",
        "Validation",
        "cz_smoke.yml"
      )

    vec_lines <-
      base::readLines(path_fragment, warn = FALSE)

    base::writeLines(
      base::sub(
        pattern = "Data/targets/cz_paleo$",
        replacement = "Data/targets/cz_paleo_changed",
        x = vec_lines
      ),
      con = path_fragment
    )

    testthat::expect_error(
      run_configuration_test_fixture(path_fixture_root),
      "differ from the semantic reference"
    )
  }
)

testthat::test_that(
  "configuration generation permits independent CV budget updates",
  {
    path_fixture_root <-
      make_configuration_test_fixture()
    path_fragment <-
      base::file.path(
        path_fixture_root,
        "Configuration",
        "Profiles",
        "Main",
        "Paleo",
        "temporal.yml"
      )
    vec_lines <-
      base::readLines(path_fragment, warn = FALSE)
    index_budget <-
      base::grep("^        n_iter_initial: 500$", vec_lines)[[1L]]
    vec_lines[[index_budget]] <-
      "        n_iter_initial: 1000"
    base::writeLines(vec_lines, path_fragment)

    testthat::expect_no_error(
      run_configuration_test_fixture(path_fixture_root)
    )
  }
)

testthat::test_that("configuration generation rejects malformed fold ladders", {
  for (
    value_ladder in base::c("c(10L, 5L)", "c(5L, 5L)", "c(1L, 10L)")
  ) {
    path_fixture_root <-
      make_configuration_test_fixture()
    path_fragment <-
      base::file.path(path_fixture_root, "Configuration/Defaults/default.yml")
    vec_lines <-
      base::readLines(path_fragment, warn = FALSE)
    vec_lines_changed <-
      base::sub(
        "grouped_fold_ladder:.*$",
        stringr::str_c("grouped_fold_ladder: !expr ", value_ladder),
        vec_lines
      )
    base::writeLines(vec_lines_changed, path_fragment)
    testthat::expect_error(
      run_configuration_test_fixture(path_fixture_root),
      "grouped_fold_ladder"
    )
  }
})

testthat::test_that(
  "configuration generation accepts only declared reference changes",
  {
    path_fixture_root <-
      make_configuration_test_fixture()

    path_cz_smoke <-
      base::file.path(
        path_fixture_root,
        "Configuration/Profiles/Validation/cz_smoke.yml"
      )
    vec_cz_smoke_lines <-
      base::readLines(path_cz_smoke)
    index_continent <-
      base::grep("^  continent_id:", vec_cz_smoke_lines)[[1L]]
    vec_cz_smoke_lines[[index_continent]] <-
      "  continent_id: \"america\""
    base::writeLines(vec_cz_smoke_lines, path_cz_smoke)

    testthat::expect_error(
      run_configuration_test_fixture(path_fixture_root),
      "continent_id"
    )

    path_changes <-
      base::file.path(path_fixture_root, "changes.csv")
    readr::write_csv(
      x = tibble::tibble(
        change_id = "test_change",
        profile_id = "project_cz_paleo",
        key_path = "continent_id",
        issue = "#1",
        rationale = "test"
      ),
      file = path_changes
    )

    testthat::expect_error(
      run_configuration_generation(
        path_manifest = base::file.path(
          path_fixture_root,
          "Configuration",
          "manifest.yml"
        ),
        path_source_root = path_fixture_root,
        path_destination_root = base::file.path(path_fixture_root, "output"),
        path_reference_changes = path_changes
      ),
      class = "configuration_reference_undeclared_change"
    )

    # Profiles inheriting from project_cz_paleo change too; `*` declares the
    #   key for every profile.
    readr::write_csv(
      x = tibble::tibble(
        change_id = "test_all_profiles",
        profile_id = "*",
        key_path = "continent_id",
        issue = "#1",
        rationale = "test"
      ),
      file = path_changes
    )

    data_profiles <-
      run_configuration_generation(
        path_manifest = base::file.path(
          path_fixture_root,
          "Configuration",
          "manifest.yml"
        ),
        path_source_root = path_fixture_root,
        path_destination_root = base::file.path(path_fixture_root, "output"),
        path_reference_changes = path_changes
      )

    list_reference_updated <-
      base::readRDS(
        base::file.path(
          path_fixture_root,
          "output/Documentation/Implementation_inventories/Configuration",
          "configuration_profile_reference_v1.rds"
        )
      )

    testthat::expect_identical(base::nrow(data_profiles), 28L)
    testthat::expect_true(
      "continent_id" %in%
        list_reference_updated[["revision_changes"]][["key_path"]]
    )
  }
)

testthat::test_that(
  "configuration generation adds only declared profiles",
  {
    path_fixture_root <-
      make_configuration_test_fixture()

    path_cz_smoke <-
      base::file.path(
        path_fixture_root,
        "Configuration/Profiles/Validation/cz_smoke.yml"
      )
    vec_cz_smoke_lines <-
      base::readLines(path_cz_smoke)
    index_modern <-
      base::grep("^project_cz_modern:", vec_cz_smoke_lines)[[1L]]
    base::writeLines(
      base::c(
        vec_cz_smoke_lines,
        "",
        base::sub(
          pattern = "^project_cz_modern:",
          replacement = "project_cz_modern_added:",
          x = vec_cz_smoke_lines[index_modern:base::length(vec_cz_smoke_lines)]
        )
      ),
      path_cz_smoke
    )

    path_manifest <-
      base::file.path(path_fixture_root, "Configuration", "manifest.yml")
    path_destination <-
      base::file.path(path_fixture_root, "output")
    path_changes <-
      base::file.path(path_fixture_root, "changes.csv")

    testthat::expect_error(
      run_configuration_test_fixture(path_fixture_root),
      "project_cz_modern_added"
    )

    readr::write_csv(
      x = tibble::tibble(
        change_id = "test_other",
        profile_id = "project_cz_paleo",
        key_path = "continent_id",
        issue = "#1",
        rationale = "test"
      ),
      file = path_changes
    )
    testthat::expect_error(
      run_configuration_generation(
        path_manifest = path_manifest,
        path_source_root = path_fixture_root,
        path_destination_root = path_destination,
        path_reference_changes = path_changes
      ),
      class = "configuration_reference_undeclared_profile"
    )
    testthat::expect_false(
      base::file.exists(
        base::file.path(path_destination, "config.yml")
      )
    )

    readr::write_csv(
      x = tibble::tibble(
        change_id = "test_added",
        profile_id = "project_cz_modern_added",
        key_path = "<profile>",
        issue = "#1",
        rationale = "test"
      ),
      file = path_changes
    )
    data_profiles <-
      run_configuration_generation(
        path_manifest = path_manifest,
        path_source_root = path_fixture_root,
        path_destination_root = path_destination,
        path_reference_changes = path_changes
      )

    list_reference_updated <-
      base::readRDS(
        base::file.path(
          path_destination,
          "Documentation/Implementation_inventories/Configuration",
          "configuration_profile_reference_v1.rds"
        )
      )

    testthat::expect_identical(base::nrow(data_profiles), 29L)
    testthat::expect_true(
      "project_cz_modern_added" %in% list_reference_updated[["profile_ids"]]
    )
    testthat::expect_identical(
      list_reference_updated[["semantic_hashes"]][["project_cz_modern_added"]],
      data_profiles[["semantic_hash"]][
        data_profiles[["profile_id"]] == "project_cz_modern_added"
      ]
    )
    testthat::expect_identical(
      utils::tail(list_reference_updated[["revision_changes"]], 1L)[[
        "key_path"
      ]],
      "<profile>"
    )
  }
)

testthat::test_that(
  "configuration generation rejects a removed profile even when declared",
  {
    path_fixture_root <-
      make_configuration_test_fixture()

    path_cz_smoke <-
      base::file.path(
        path_fixture_root,
        "Configuration/Profiles/Validation/cz_smoke.yml"
      )
    vec_cz_smoke_lines <-
      base::readLines(path_cz_smoke)
    index_modern <-
      base::grep("^project_cz_modern:", vec_cz_smoke_lines)[[1L]]
    base::writeLines(
      vec_cz_smoke_lines[base::seq_len(index_modern - 2L)],
      path_cz_smoke
    )

    path_changes <-
      base::file.path(path_fixture_root, "changes.csv")
    readr::write_csv(
      x = tibble::tibble(
        change_id = "test_other",
        profile_id = "project_cz_paleo",
        key_path = "continent_id",
        issue = "#1",
        rationale = "test"
      ),
      file = path_changes
    )

    testthat::expect_error(
      run_configuration_test_fixture(path_fixture_root),
      "project_cz_modern"
    )
    testthat::expect_error(
      run_configuration_generation(
        path_manifest = base::file.path(
          path_fixture_root,
          "Configuration",
          "manifest.yml"
        ),
        path_source_root = path_fixture_root,
        path_destination_root = base::file.path(path_fixture_root, "output"),
        path_reference_changes = path_changes
      ),
      class = "configuration_reference_profile_removed"
    )
  }
)

testthat::test_that(
  "configuration generation rejects EPSG:3035 outside Europe",
  {
    path_fixture_root <-
      make_configuration_test_fixture()

    path_default <-
      base::file.path(path_fixture_root, "Configuration/Defaults/default.yml")
    vec_default_lines <-
      base::readLines(path_default)
    index_america <-
      base::grep("^    america:", vec_default_lines)[[1L]]
    vec_default_lines[[index_america]] <- "    america: 3035"
    base::writeLines(vec_default_lines, path_default)

    testthat::expect_error(
      run_configuration_test_fixture(path_fixture_root),
      "EPSG:3035 outside Europe"
    )
  }
)

testthat::test_that(
  "configuration generation requires a projection for every continent",
  {
    path_fixture_root <-
      make_configuration_test_fixture()

    readr::write_csv(
      x = tibble::tibble(
        scale_id = "africa",
        scale = "continental",
        continent_id = "africa"
      ),
      file = base::file.path(path_fixture_root, "Data/Input/spatial_grid.csv")
    )

    testthat::expect_error(
      run_configuration_test_fixture(path_fixture_root),
      "lacks a projection"
    )
  }
)
