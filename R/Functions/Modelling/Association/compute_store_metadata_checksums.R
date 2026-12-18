#' @title Compute Checksums of Targets Store Metadata
#' @description
#' Computes the MD5 checksum of the metadata file (`meta/meta`) of each
#' targets store, so that a read-only workflow can show that no store was
#' changed while it ran.
#' @param vec_store_paths
#' Character vector of targets store paths. May be empty.
#' @return
#' A tibble with one row per unique store path and the columns
#' `store_path` and `meta_md5` (`NA` when the store has no metadata file).
#' @details
#' Every `targets` function that writes to a store, including
#' `tar_make()`, `tar_invalidate()`, `tar_prune()` and `tar_destroy()`,
#' rewrites `meta/meta`, so equal checksums before and after a run show
#' that the run left the target metadata, including its timestamps,
#' unchanged.
#' @examples
#' \dontrun{
#' compute_store_metadata_checksums(
#'   vec_store_paths = here::here(
#'     "Data/targets/paleo_temporal_europe/pipeline_paleo_temporal"
#'   )
#' )
#' }
#' @export
compute_store_metadata_checksums <- function(vec_store_paths) {
  assertthat::assert_that(
    base::is.character(vec_store_paths) &&
      !base::anyNA(vec_store_paths),
    msg = "`vec_store_paths` must be a character vector without NA."
  )

  vec_store_paths_unique <-
    base::unique(vec_store_paths)

  vec_meta_paths <-
    base::file.path(vec_store_paths_unique, "meta", "meta")

  vec_meta_md5 <-
    vec_meta_paths |>
    purrr::map_chr(
      .f = ~ {
        if (
          !base::file.exists(.x)
        ) {
          return(NA_character_)
        }
        base::unname(tools::md5sum(files = .x))
      }
    )

  res <-
    tibble::tibble(
      store_path = vec_store_paths_unique,
      meta_md5 = vec_meta_md5
    )

  return(res)
}
