testthat::test_that(
  "compute_store_metadata_checksums() hashes the metadata file",
  {
    path_store <-
      base::tempfile(pattern = "store_")

    base::dir.create(
      path = base::file.path(path_store, "meta"),
      recursive = TRUE
    )

    base::writeLines(
      text = "name|data",
      con = base::file.path(path_store, "meta", "meta")
    )

    res <-
      compute_store_metadata_checksums(
        vec_store_paths = base::c(path_store, path_store, "missing_store")
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_named(res, base::c("store_path", "meta_md5"))
    testthat::expect_equal(
      dplyr::pull(res, store_path),
      base::c(path_store, "missing_store")
    )
    testthat::expect_equal(
      dplyr::pull(res, meta_md5),
      base::c(
        base::unname(
          tools::md5sum(files = base::file.path(path_store, "meta", "meta"))
        ),
        NA_character_
      )
    )
  }
)

testthat::test_that(
  "compute_store_metadata_checksums() detects a changed store",
  {
    path_store <-
      base::tempfile(pattern = "store_")

    base::dir.create(
      path = base::file.path(path_store, "meta"),
      recursive = TRUE
    )

    path_meta <-
      base::file.path(path_store, "meta", "meta")

    base::writeLines(text = "name|data", con = path_meta)

    res_before <-
      compute_store_metadata_checksums(vec_store_paths = path_store)

    base::writeLines(text = "name|data|time", con = path_meta)

    res_after <-
      compute_store_metadata_checksums(vec_store_paths = path_store)

    testthat::expect_false(
      dplyr::pull(res_before, meta_md5) == dplyr::pull(res_after, meta_md5)
    )
  }
)

testthat::test_that(
  "compute_store_metadata_checksums() accepts empty input",
  {
    res <-
      compute_store_metadata_checksums(vec_store_paths = base::character())

    testthat::expect_equal(base::nrow(res), 0L)
    testthat::expect_named(res, base::c("store_path", "meta_md5"))
  }
)

testthat::test_that(
  "compute_store_metadata_checksums() rejects invalid paths",
  {
    testthat::expect_error(
      compute_store_metadata_checksums(vec_store_paths = 1),
      regexp = "`vec_store_paths`"
    )

    testthat::expect_error(
      compute_store_metadata_checksums(vec_store_paths = NA_character_),
      regexp = "`vec_store_paths`"
    )
  }
)
