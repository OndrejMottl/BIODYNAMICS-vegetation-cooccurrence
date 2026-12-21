testthat::test_that(
  "save_configuration_profile_reference() writes declared changes",
  {
    list_reference <-
      build_configuration_reference_fixture()
    list_profiles_new <-
      list_reference[["resolved_profiles"]]
    list_profiles_new[["p1"]][["m"]][["flag"]] <- FALSE
    list_profiles_new[["p1"]][["continent_id"]] <- "europe"
    list_profiles_new[["p2"]][["continent_id"]] <- "america"
    path_reference <-
      base::tempfile(fileext = ".rds")

    res <-
      save_configuration_profile_reference(
        list_reference = list_reference,
        list_profiles_new = list_profiles_new,
        data_declared_changes = build_configuration_declared_changes_fixture(
          profile_id = base::c("p1", "*"),
          key_path = base::c("m.flag", "continent_id")
        ),
        path_reference = path_reference
      )

    list_saved <-
      base::readRDS(path_reference)

    testthat::expect_identical(res, list_saved)
    testthat::expect_identical(
      list_saved[["resolved_profiles"]],
      list_profiles_new
    )
    testthat::expect_equal(
      list_saved[["semantic_hashes"]][["p1"]],
      digest::digest(object = list_profiles_new[["p1"]], algo = "sha256")
    )
    testthat::expect_equal(base::nrow(list_saved[["revision_changes"]]), 3L)
    testthat::expect_equal(list_saved[["reference_version"]], 1L)
  }
)

testthat::test_that(
  "save_configuration_profile_reference() rejects undeclared changes",
  {
    list_reference <-
      build_configuration_reference_fixture()
    list_profiles_new <-
      list_reference[["resolved_profiles"]]
    list_profiles_new[["p2"]][["a"]] <- 3
    path_reference <-
      base::tempfile(fileext = ".rds")

    testthat::expect_error(
      save_configuration_profile_reference(
        list_reference = list_reference,
        list_profiles_new = list_profiles_new,
        data_declared_changes = build_configuration_declared_changes_fixture(
          profile_id = "p1",
          key_path = "a"
        ),
        path_reference = path_reference
      ),
      class = "configuration_reference_undeclared_change"
    )
    testthat::expect_false(base::file.exists(path_reference))
  }
)

testthat::test_that(
  "save_configuration_profile_reference() validates its inputs",
  {
    testthat::expect_error(
      save_configuration_profile_reference(
        list_reference = base::list(),
        list_profiles_new = base::list(),
        data_declared_changes = build_configuration_declared_changes_fixture(
          profile_id = "p1",
          key_path = "a"
        ),
        path_reference = "x.rds"
      ),
      "semantic reference"
    )
    testthat::expect_error(
      save_configuration_profile_reference(
        list_reference = build_configuration_reference_fixture(),
        list_profiles_new = purrr::chuck(
          build_configuration_reference_fixture(),
          "resolved_profiles"
        ),
        data_declared_changes = tibble::tibble(profile_id = "p1"),
        path_reference = "x.rds"
      ),
      "declared-changes schema"
    )
  }
)

testthat::test_that(
  "save_configuration_profile_reference() adds a declared profile",
  {
    list_reference <-
      build_configuration_reference_fixture()
    list_profiles_new <-
      list_reference[["resolved_profiles"]]
    list_profiles_new[["p1"]][["m"]][["flag"]] <- FALSE
    list_profiles_new[["p3"]] <-
      base::list(a = 3, m = base::list(flag = FALSE))
    path_reference <-
      base::tempfile(fileext = ".rds")

    res <-
      save_configuration_profile_reference(
        list_reference = list_reference,
        list_profiles_new = list_profiles_new,
        data_declared_changes = build_configuration_declared_changes_fixture(
          profile_id = base::c("p1", "p3"),
          key_path = base::c("m.flag", "<profile>")
        ),
        path_reference = path_reference
      )

    list_saved <-
      base::readRDS(path_reference)

    testthat::expect_identical(res, list_saved)
    testthat::expect_identical(
      list_saved[["profile_ids"]],
      base::c("p1", "p2", "p3")
    )
    testthat::expect_identical(
      list_saved[["resolved_profiles"]],
      list_profiles_new
    )
    testthat::expect_identical(
      base::names(list_saved[["semantic_hashes"]]),
      base::c("p1", "p2", "p3")
    )
    testthat::expect_equal(
      list_saved[["semantic_hashes"]][["p3"]],
      digest::digest(object = list_profiles_new[["p3"]], algo = "sha256")
    )
    testthat::expect_equal(
      list_saved[["aggregate_semantic_sha256"]],
      digest::digest(object = list_profiles_new, algo = "sha256")
    )
    testthat::expect_identical(
      list_saved[["revision_changes"]][["profile_id"]],
      base::c("p1", "p3")
    )
    testthat::expect_identical(
      list_saved[["revision_changes"]][["key_path"]],
      base::c("m.flag", "<profile>")
    )
  }
)

testthat::test_that(
  "save_configuration_profile_reference() rejects an undeclared new profile",
  {
    list_reference <-
      build_configuration_reference_fixture()
    list_profiles_new <-
      list_reference[["resolved_profiles"]]
    list_profiles_new[["p3"]] <-
      base::list(a = 3, m = base::list(flag = FALSE))
    path_reference <-
      base::tempfile(fileext = ".rds")

    testthat::expect_error(
      save_configuration_profile_reference(
        list_reference = list_reference,
        list_profiles_new = list_profiles_new,
        data_declared_changes = build_configuration_declared_changes_fixture(
          profile_id = "p1",
          key_path = "a"
        ),
        path_reference = path_reference
      ),
      class = "configuration_reference_undeclared_profile"
    )
    testthat::expect_error(
      save_configuration_profile_reference(
        list_reference = list_reference,
        list_profiles_new = list_profiles_new,
        data_declared_changes = build_configuration_declared_changes_fixture(
          profile_id = "p1",
          key_path = "a"
        ),
        path_reference = path_reference
      ),
      "p3"
    )
    testthat::expect_false(base::file.exists(path_reference))
  }
)

testthat::test_that(
  "save_configuration_profile_reference() rejects invalid profile rows",
  {
    list_reference <-
      build_configuration_reference_fixture()
    list_profiles_new <-
      list_reference[["resolved_profiles"]]
    list_profiles_new[["p3"]] <-
      base::list(a = 3, m = base::list(flag = FALSE))
    path_reference <-
      base::tempfile(fileext = ".rds")

    testthat::expect_error(
      save_configuration_profile_reference(
        list_reference = list_reference,
        list_profiles_new = list_profiles_new,
        data_declared_changes = build_configuration_declared_changes_fixture(
          profile_id = base::c("p3", "*"),
          key_path = base::c("<profile>", "<profile>")
        ),
        path_reference = path_reference
      ),
      class = "configuration_reference_invalid_profile_declaration"
    )
    testthat::expect_error(
      save_configuration_profile_reference(
        list_reference = list_reference,
        list_profiles_new = list_profiles_new,
        data_declared_changes = build_configuration_declared_changes_fixture(
          profile_id = base::c("p3", "p1"),
          key_path = base::c("<profile>", "<profile>")
        ),
        path_reference = path_reference
      ),
      class = "configuration_reference_invalid_profile_declaration"
    )
    testthat::expect_false(base::file.exists(path_reference))
  }
)

testthat::test_that(
  "save_configuration_profile_reference() ignores an already applied row",
  {
    list_reference <-
      build_configuration_reference_fixture()
    list_profiles_new <-
      list_reference[["resolved_profiles"]]
    list_profiles_new[["p3"]] <-
      base::list(a = 3, m = base::list(flag = FALSE))
    path_reference_first <-
      base::tempfile(fileext = ".rds")
    path_reference_second <-
      base::tempfile(fileext = ".rds")
    data_declared <-
      build_configuration_declared_changes_fixture(
        profile_id = base::c("p3", "p1"),
        key_path = base::c("<profile>", "a")
      )

    list_reference_first <-
      save_configuration_profile_reference(
        list_reference = list_reference,
        list_profiles_new = list_profiles_new,
        data_declared_changes = data_declared[1, ],
        path_reference = path_reference_first
      )
    list_profiles_new[["p1"]][["a"]] <- 10

    list_saved <-
      save_configuration_profile_reference(
        list_reference = list_reference_first,
        list_profiles_new = list_profiles_new,
        data_declared_changes = data_declared,
        path_reference = path_reference_second
      )

    testthat::expect_identical(
      list_saved[["revision_changes"]][["key_path"]],
      base::c("<profile>", "a")
    )
    testthat::expect_identical(
      list_saved[["profile_ids"]],
      base::c("p1", "p2", "p3")
    )
  }
)

testthat::test_that(
  "save_configuration_profile_reference() rejects a removed profile",
  {
    list_reference <-
      build_configuration_reference_fixture()
    list_profiles_new <-
      list_reference[["resolved_profiles"]][1]
    path_reference <-
      base::tempfile(fileext = ".rds")

    testthat::expect_error(
      save_configuration_profile_reference(
        list_reference = list_reference,
        list_profiles_new = list_profiles_new,
        data_declared_changes = build_configuration_declared_changes_fixture(
          profile_id = "p2",
          key_path = "a"
        ),
        path_reference = path_reference
      ),
      class = "configuration_reference_profile_removed"
    )
    testthat::expect_false(base::file.exists(path_reference))
  }
)

testthat::test_that(
  "save_configuration_profile_reference() reports only when verbose",
  {
    list_reference <-
      build_configuration_reference_fixture()
    list_profiles_new <-
      list_reference[["resolved_profiles"]]
    list_profiles_new[["p1"]][["continent_id"]] <- "europe"

    data_declared_changes <-
      build_configuration_declared_changes_fixture(
        profile_id = "p1",
        key_path = "continent_id"
      )

    testthat::expect_message(
      save_configuration_profile_reference(
        list_reference = list_reference,
        list_profiles_new = list_profiles_new,
        data_declared_changes = data_declared_changes,
        path_reference = base::tempfile(fileext = ".rds")
      ),
      "declared difference"
    )

    testthat::expect_no_message(
      save_configuration_profile_reference(
        list_reference = list_reference,
        list_profiles_new = list_profiles_new,
        data_declared_changes = data_declared_changes,
        path_reference = base::tempfile(fileext = ".rds"),
        verbose = FALSE
      )
    )

    testthat::expect_error(
      save_configuration_profile_reference(
        list_reference = list_reference,
        list_profiles_new = list_profiles_new,
        data_declared_changes = data_declared_changes,
        path_reference = base::tempfile(fileext = ".rds"),
        verbose = "yes"
      ),
      "verbose"
    )
  }
)
