testthat::test_that(
  "diagnose_model_store_freshness() reports a missing store",
  {
    res <-
      diagnose_model_store_freshness(
        pipeline_script = "pipeline.R",
        store_path = base::file.path(base::tempdir(), "no_such_store"),
        profile_id = "profile"
      )

    testthat::expect_equal(res[["finding_type"]], "store_missing")
    testthat::expect_false(res[["flag_blocking"]])

    # A missing store is reported before the pipeline is defined, so its
    #   error option is not known yet.
    res_unknown_mode <-
      diagnose_model_store_freshness(
        pipeline_script = "pipeline.R",
        store_path = base::file.path(base::tempdir(), "no_such_store"),
        profile_id = "profile",
        error_mode = NULL
      )

    testthat::expect_equal(res_unknown_mode[["finding_type"]], "store_missing")
  }
)

testthat::test_that(
  "diagnose_model_store_freshness() validates its inputs",
  {
    testthat::expect_error(
      diagnose_model_store_freshness(
        pipeline_script = 1,
        store_path = "store",
        profile_id = "profile"
      ),
      "pipeline script"
    )
    testthat::expect_error(
      diagnose_model_store_freshness(
        pipeline_script = "pipeline.R",
        store_path = base::tempdir(),
        profile_id = "profile",
        data_manifest = tibble::tibble(name = "a"),
        data_edges = build_test_edges()
      ),
      "required columns"
    )
    testthat::expect_error(
      diagnose_model_store_freshness(
        pipeline_script = "pipeline.R",
        store_path = base::tempdir(),
        profile_id = "profile",
        data_manifest = build_test_manifest(),
        data_edges = build_test_edges(),
        error_mode = 1L
      ),
      "must be one string"
    )
    testthat::expect_error(
      diagnose_model_store_freshness(
        pipeline_script = "pipeline.R",
        store_path = base::tempdir(),
        profile_id = "profile",
        data_manifest = build_test_manifest(),
        data_edges = build_test_edges(),
        error_mode = base::c("null", "stop")
      ),
      "must be one string"
    )
  }
)

testthat::test_that(
  "diagnose_model_store_freshness() returns no blocking finding when current",
  {
    data_manifest <-
      build_test_manifest()
    vec_inspected <- NULL

    res <-
      diagnose_model_store_freshness(
        pipeline_script = "pipeline.R",
        store_path = base::tempdir(),
        profile_id = "profile",
        data_manifest = data_manifest,
        data_edges = build_test_edges(),
        outdated_function = function(names, ...) {
          vec_inspected <<-
            capture_selected_names(
              names = rlang::enquo(names),
              vec_all = data_manifest[["name"]]
            )
          base::character()
        },
        read_target_function = function(name, ...) 1L,
        load_metadata_function = function(...) {
          tibble::tibble(
            name = data_manifest[["name"]],
            error = NA_character_
          )
        }
      )

    testthat::expect_setequal(
      vec_inspected,
      base::c("data_raw", "mod_fit", "list_partition")
    )
    testthat::expect_false(base::any(res[["flag_blocking"]]))
    testthat::expect_equal(
      res[["target_name"]],
      "data_progress"
    )
    testthat::expect_equal(
      res[["finding_type"]],
      "always_cued_not_evaluated"
    )
  }
)

testthat::test_that(
  "diagnose_model_store_freshness() reports outdated and unbuilt targets",
  {
    data_manifest <-
      build_test_manifest()

    res <-
      diagnose_model_store_freshness(
        pipeline_script = "pipeline.R",
        store_path = base::tempdir(),
        profile_id = "profile",
        data_manifest = data_manifest,
        data_edges = build_test_edges(),
        outdated_function = function(...) "mod_fit",
        read_target_function = function(name, ...) 1L,
        load_metadata_function = function(...) {
          tibble::tibble(
            name = base::setdiff(data_manifest[["name"]], "list_partition"),
            error = NA_character_
          )
        }
      )

    testthat::expect_equal(
      res[["target_name"]][res[["finding_type"]] == "outdated"],
      "mod_fit"
    )
    testthat::expect_equal(
      res[["target_name"]][res[["finding_type"]] == "missing_metadata"],
      "list_partition"
    )
  }
)

testthat::test_that(
  "diagnose_model_store_freshness() propagates a changed configuration",
  {
    data_manifest <-
      build_test_manifest()

    res <-
      diagnose_model_store_freshness(
        pipeline_script = "pipeline.R",
        store_path = base::tempdir(),
        profile_id = "profile",
        data_manifest = data_manifest,
        data_edges = build_test_edges(),
        outdated_function = function(...) base::character(),
        read_target_function = function(name, ...) 2L,
        load_metadata_function = function(...) {
          tibble::tibble(
            name = data_manifest[["name"]],
            error = NA_character_
          )
        }
      )

    testthat::expect_equal(
      res[["target_name"]][res[["finding_type"]] == "config_changed"],
      "config_input"
    )
    testthat::expect_setequal(
      res[["target_name"]][res[["finding_type"]] == "outdated"],
      base::c("data_raw", "mod_fit", "list_partition")
    )
  }
)

testthat::test_that(
  "diagnose_model_store_freshness() reports a swapped VegVault release",
  {
    path_vault <-
      withr::local_tempfile(fileext = ".sqlite")
    path_vault_rebuilt <-
      withr::local_tempfile(fileext = ".sqlite")
    path_vault_previous <-
      withr::local_tempfile(fileext = ".sqlite")

    list_version_tables <-
      base::list(
        tibble::tibble(
          id = 5L,
          version = "2.0.0",
          git_commit = "f19d588",
          manifest_sha256 = "hash_accepted"
        ),
        tibble::tibble(
          id = 5L,
          version = "2.0.0",
          git_commit = "f19d588",
          manifest_sha256 = "hash_rebuilt"
        ),
        tibble::tibble(
          id = 4L,
          version = "1.0.0"
        )
      )

    purrr::walk2(
      .x = base::c(path_vault, path_vault_rebuilt, path_vault_previous),
      .y = list_version_tables,
      .f = ~ {
        connection_vault <-
          DBI::dbConnect(
            drv = RSQLite::SQLite(),
            dbname = .x
          )
        DBI::dbWriteTable(
          conn = connection_vault,
          name = "version_control",
          value = .y
        )
        DBI::dbDisconnect(connection_vault)
      }
    )

    command_release <-
      stringr::str_glue(
        "load_vegvault_database_version(",
        "path_to_vegvault = {base::deparse(path_vault)}, ",
        "vegvault_version = \"2.0.0\")"
      ) |>
      base::as.character()

    data_manifest <-
      tibble::tibble(
        name = base::c("config_vegvault_release", "data_vegvault_extracted"),
        command = base::c(command_release, "config_vegvault_release"),
        cue_mode = base::c("always", "thorough")
      )

    data_edges <-
      tibble::tibble(
        from = "config_vegvault_release",
        to = "data_vegvault_extracted"
      )

    data_release_cached <-
      load_vegvault_database_version(
        path_to_vegvault = path_vault,
        vegvault_version = "2.0.0"
      )

    list_arguments <-
      base::list(
        pipeline_script = "pipeline.R",
        store_path = base::tempdir(),
        profile_id = "profile",
        data_manifest = data_manifest,
        data_edges = data_edges,
        outdated_function = function(...) base::character(),
        read_target_function = function(name, ...) data_release_cached,
        load_metadata_function = function(...) {
          tibble::tibble(
            name = data_manifest[["name"]],
            error = NA_character_
          )
        }
      )

    res_current <-
      rlang::exec(.fn = diagnose_model_store_freshness, !!!list_arguments)

    base::file.copy(
      from = path_vault_rebuilt,
      to = path_vault,
      overwrite = TRUE
    )

    res_rebuilt <-
      rlang::exec(.fn = diagnose_model_store_freshness, !!!list_arguments)

    base::file.copy(
      from = path_vault_previous,
      to = path_vault,
      overwrite = TRUE
    )

    res_previous <-
      rlang::exec(.fn = diagnose_model_store_freshness, !!!list_arguments)

    testthat::expect_s3_class(data_release_cached, "tbl_df")
    testthat::expect_false(
      "config_changed" %in% res_current[["finding_type"]]
    )
    testthat::expect_equal(
      res_rebuilt[["target_name"]][
        res_rebuilt[["finding_type"]] == "config_changed"
      ],
      "config_vegvault_release"
    )
    testthat::expect_equal(
      res_rebuilt[["target_name"]][
        res_rebuilt[["finding_type"]] == "outdated"
      ],
      "data_vegvault_extracted"
    )
    testthat::expect_equal(
      res_previous[["target_name"]][
        res_previous[["finding_type"]] == "config_changed"
      ],
      "config_vegvault_release"
    )
  }
)

testthat::test_that(
  "diagnose_model_store_freshness() classifies cached errors",
  {
    data_manifest <-
      build_test_manifest()

    res <-
      diagnose_model_store_freshness(
        pipeline_script = "pipeline.R",
        store_path = base::tempdir(),
        profile_id = "profile",
        data_manifest = data_manifest,
        data_edges = build_test_edges(),
        outdated_function = function(...) base::character(),
        read_target_function = function(name, ...) 1L,
        load_metadata_function = function(...) {
          tibble::tibble(
            name = base::c("config_input", "data_raw", "mod_fit"),
            error = base::c(NA_character_, NA_character_, "boom")
          )
        }
      )

    testthat::expect_equal(
      res[["target_name"]][res[["finding_type"]] == "errored_unexpected"],
      "mod_fit"
    )
    # The skipped downstream target is attributed to the error.
    testthat::expect_false(
      "list_partition" %in%
        res[["target_name"]][res[["finding_type"]] == "missing_metadata"]
    )
  }
)

testthat::test_that(
  "diagnose_model_store_freshness() flags models built on a failing target",
  {
    data_manifest <-
      build_test_manifest() |>
      dplyr::bind_rows(
        tibble::tibble(
          name = "data_schedule",
          command = "data_raw",
          cue_mode = "thorough"
        )
      )
    data_edges <-
      build_test_edges() |>
      dplyr::bind_rows(
        tibble::tibble(from = "data_raw", to = "data_schedule")
      )
    list_arguments <-
      base::list(
        pipeline_script = "pipeline.R",
        store_path = base::tempdir(),
        profile_id = "profile",
        data_manifest = data_manifest,
        data_edges = data_edges,
        outdated_function = function(...) base::character(),
        read_target_function = function(name, ...) 1L,
        load_metadata_function = function(...) {
          tibble::tibble(
            name = data_manifest[["name"]],
            error = base::c(
              NA_character_,
              "No positive spatial MEM eigenvectors are supported.",
              NA_character_,
              NA_character_,
              NA_character_,
              NA_character_
            )
          )
        }
      )

    res <-
      rlang::exec(.fn = diagnose_model_store_freshness, !!!list_arguments)

    vec_flagged <-
      res[["target_name"]][res[["finding_type"]] == "built_on_failed_upstream"]

    # The model and its result were built from a cached value of a target
    #   that now fails; the non-model schedule cannot enter a result alone.
    testthat::expect_setequal(vec_flagged, base::c("mod_fit", "list_partition"))
    testthat::expect_true(
      base::all(
        res[["flag_blocking"]][
          res[["finding_type"]] == "built_on_failed_upstream"
        ]
      )
    )
    testthat::expect_true(
      base::all(
        res[["detail"]][
          res[["finding_type"]] == "built_on_failed_upstream"
        ] == "data_raw"
      )
    )
    testthat::expect_false(
      "infeasible_unit_not_evaluated" %in% res[["finding_type"]]
    )

    # Under error = "null" the failing target returns NULL and downstream
    #   targets are built on that value by design.
    res_null <-
      rlang::exec(
        .fn = diagnose_model_store_freshness,
        !!!list_arguments,
        error_mode = "null"
      )

    testthat::expect_false(
      "built_on_failed_upstream" %in% res_null[["finding_type"]]
    )

    # A model built on a failing registered check does not make the unit
    #   fitted: the unit stays wholly infeasible and the model stays flagged.
    data_manifest_root <-
      tibble::tibble(
        name = base::c(
          "config_input",
          "list_spatial_mev_core_basis",
          "mod_fit",
          "list_partition",
          "data_side"
        ),
        command = base::c(
          "1L", "config_input", "list_spatial_mev_core_basis", "mod_fit",
          "config_input"
        ),
        cue_mode = base::c(
          "always", "thorough", "thorough", "thorough", "thorough"
        )
      )

    res_root <-
      diagnose_model_store_freshness(
        pipeline_script = "pipeline.R",
        store_path = base::tempdir(),
        profile_id = "profile",
        data_manifest = data_manifest_root,
        data_edges = tibble::tibble(
          from = base::c(
            "config_input", "list_spatial_mev_core_basis", "mod_fit",
            "config_input"
          ),
          to = base::c(
            "list_spatial_mev_core_basis", "mod_fit", "list_partition",
            "data_side"
          )
        ),
        outdated_function = function(...) "data_side",
        read_target_function = function(name, ...) 1L,
        load_metadata_function = function(...) {
          tibble::tibble(
            name = data_manifest_root[["name"]],
            error = base::c(
              NA_character_,
              "No positive spatial MEM eigenvectors are supported.",
              NA_character_,
              NA_character_,
              NA_character_
            )
          )
        }
      )

    testthat::expect_equal(
      res_root[["target_name"]][
        res_root[["finding_type"]] == "infeasible_unit_not_evaluated"
      ],
      "data_side"
    )
    testthat::expect_setequal(
      res_root[["target_name"]][res_root[["flag_blocking"]]],
      base::c("mod_fit", "list_partition")
    )
    testthat::expect_true(
      base::all(
        res_root[["finding_type"]][res_root[["flag_blocking"]]] ==
          "built_on_failed_upstream"
      )
    )
  }
)

testthat::test_that(
  "diagnose_model_store_freshness() relaxes an unfitted infeasible unit",
  {
    data_manifest <-
      tibble::tibble(
        name = base::c(
          "config_input",
          "data_coords",
          "flag_available_core_count_validated",
          "mod_fit",
          "list_side",
          "mod_side",
          "data_prep"
        ),
        command = base::c(
          "1L",
          "config_input",
          "data_coords",
          "flag_available_core_count_validated",
          "config_input",
          "list_side",
          "config_input"
        ),
        cue_mode = base::c(
          "always", "thorough", "thorough", "thorough", "thorough",
          "thorough", "thorough"
        )
      )
    data_edges <-
      tibble::tibble(
        from = base::c(
          "config_input",
          "data_coords",
          "flag_available_core_count_validated",
          "config_input",
          "list_side",
          "config_input",
          "data_prep"
        ),
        to = base::c(
          "data_coords",
          "flag_available_core_count_validated",
          "mod_fit",
          "list_side",
          "mod_side",
          "data_prep",
          "mod_fit"
        )
      )
    data_metadata <-
      tibble::tibble(
        name = base::c(
          "config_input",
          "data_coords",
          "flag_available_core_count_validated",
          "data_prep"
        ),
        error = base::c(
          NA_character_,
          NA_character_,
          "Not enough cores in this spatial window. Found 3 core(s).",
          NA_character_
        )
      )

    res <-
      diagnose_model_store_freshness(
        pipeline_script = "pipeline.R",
        store_path = base::tempdir(),
        profile_id = "profile",
        data_manifest = data_manifest,
        data_edges = data_edges,
        outdated_function = function(...) "data_prep",
        read_target_function = function(name, ...) 1L,
        load_metadata_function = function(...) data_metadata
      )

    # The outdated input of the model behind the failing check cannot enter
    #   a result; the model on a branch the check does not stop was never
    #   built, so it stays blocking.
    testthat::expect_equal(
      res[["target_name"]][
        res[["finding_type"]] == "infeasible_unit_not_evaluated"
      ],
      "data_prep"
    )
    testthat::expect_setequal(
      res[["target_name"]][res[["flag_blocking"]]],
      base::c("list_side", "mod_side")
    )
    testthat::expect_true(
      base::all(
        res[["finding_type"]][res[["flag_blocking"]]] == "missing_metadata"
      )
    )
    testthat::expect_true(
      base::all(
        res[["detail"]][
          res[["finding_type"]] == "infeasible_unit_not_evaluated"
        ] == "insufficient_cores"
      )
    )

    # A cascade error left on another branch is not a root, so its stale
    #   inputs do not keep the unit blocking.
    res_cascade <-
      diagnose_model_store_freshness(
        pipeline_script = "pipeline.R",
        store_path = base::tempdir(),
        profile_id = "profile",
        data_manifest = data_manifest,
        data_edges = data_edges,
        outdated_function = function(...) base::character(),
        read_target_function = function(name, ...) 1L,
        load_metadata_function = function(...) {
          dplyr::bind_rows(
            data_metadata,
            tibble::tibble(
              name = "mod_side",
              error = "there is no package called 'qs'"
            )
          )
        }
      )

    testthat::expect_false(base::any(res_cascade[["flag_blocking"]]))
    testthat::expect_equal(
      res_cascade[["target_name"]][
        res_cascade[["finding_type"]] == "infeasible_unit_not_evaluated"
      ],
      "list_side"
    )

    # A stale input of the failing check keeps every finding blocking.
    res_stale <-
      diagnose_model_store_freshness(
        pipeline_script = "pipeline.R",
        store_path = base::tempdir(),
        profile_id = "profile",
        data_manifest = data_manifest,
        data_edges = data_edges,
        outdated_function = function(...) "data_coords",
        read_target_function = function(name, ...) 1L,
        load_metadata_function = function(...) data_metadata
      )

    testthat::expect_false(
      "infeasible_unit_not_evaluated" %in% res_stale[["finding_type"]]
    )
    testthat::expect_setequal(
      res_stale[["target_name"]][
        res_stale[["finding_type"]] == "missing_metadata"
      ],
      base::c("list_side", "mod_side")
    )
    testthat::expect_true(
      base::all(
        res_stale[["flag_blocking"]][
          res_stale[["finding_type"]] %in%
            base::c("outdated", "missing_metadata")
        ]
      )
    )

    # A unit holding a fitted model is not treated as wholly infeasible.
    res_fitted <-
      diagnose_model_store_freshness(
        pipeline_script = "pipeline.R",
        store_path = base::tempdir(),
        profile_id = "profile",
        data_manifest = data_manifest,
        data_edges = data_edges,
        outdated_function = function(...) "mod_side",
        read_target_function = function(name, ...) 1L,
        load_metadata_function = function(...) {
          dplyr::bind_rows(
            data_metadata,
            tibble::tibble(
              name = base::c("list_side", "mod_side"),
              error = NA_character_
            )
          )
        }
      )

    testthat::expect_equal(
      res_fitted[["target_name"]][
        res_fitted[["finding_type"]] == "outdated"
      ],
      "mod_side"
    )
    testthat::expect_true(
      base::all(
        res_fitted[["flag_blocking"]][
          res_fitted[["finding_type"]] == "outdated"
        ]
      )
    )

    # One registered root on current inputs suffices, even when an older
    #   registered root error elsewhere in the unit has a stale input.
    res_two_roots <-
      diagnose_model_store_freshness(
        pipeline_script = "pipeline.R",
        store_path = base::tempdir(),
        profile_id = "profile",
        data_manifest = data_manifest |>
          dplyr::bind_rows(
            tibble::tibble(
              name = base::c(
                "config_spatial_crs_for_unit",
                "list_spatial_mev_core_basis"
              ),
              command = base::c("2L", "config_spatial_crs_for_unit"),
              cue_mode = base::c("always", "thorough")
            )
          ),
        data_edges = data_edges |>
          dplyr::bind_rows(
            tibble::tibble(
              from = base::c(
                "config_spatial_crs_for_unit",
                "list_spatial_mev_core_basis"
              ),
              to = base::c("list_spatial_mev_core_basis", "mod_fit")
            )
          ),
        outdated_function = function(...) base::character(),
        read_target_function = function(name, ...) 1L,
        load_metadata_function = function(...) {
          tibble::tibble(
            name = "list_spatial_mev_core_basis",
            error = "Too few projected locations to construct spatial MEM."
          ) |>
            dplyr::bind_rows(data_metadata)
        }
      )

    testthat::expect_setequal(
      res_two_roots[["target_name"]][
        res_two_roots[["finding_type"]] == "infeasible_unit_not_evaluated"
      ],
      base::c("config_spatial_crs_for_unit", "mod_fit")
    )
    testthat::expect_setequal(
      res_two_roots[["target_name"]][res_two_roots[["flag_blocking"]]],
      base::c("list_side", "mod_side")
    )
  }
)
