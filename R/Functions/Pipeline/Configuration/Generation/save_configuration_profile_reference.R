#' @title Save an Updated Configuration Profile Reference
#' @description
#' Replaces the resolved profiles of the configuration semantic reference with
#' new ones, but only when every difference was declared in advance. Profiles
#' that are new to the reference are added when declared as added.
#' @param list_reference
#' Current semantic reference, as read from its `.rds` file.
#' @param list_profiles_new
#' Named list of new resolved profiles, prepared exactly as the generator
#' compares them with the reference. It must hold every reference profile and
#' may hold further, declared profiles.
#' @param data_declared_changes
#' Data frame with columns `change_id`, `profile_id`, `key_path`, `issue`,
#' and `rationale`. `profile_id` may be `*` to declare a change for every
#' reference profile. A row whose `key_path` is `<profile>` declares the
#' profile named in `profile_id` as added; `*` is not allowed with it.
#' @param path_reference
#' File to write the updated reference to.
#' @param verbose
#' Logical scalar. Report the number of applied differences and added
#' profiles (default `TRUE`).
#' @return
#' Invisibly, the updated reference list.
#' @details
#' Differences are found with [build_configuration_reference_diff()]. The
#' function aborts when any difference is undeclared. Declared rows without
#' a current difference are treated as already applied. The updated reference
#' keeps its structure: `resolved_profiles`, `semantic_hashes` (SHA-256 of
#' each profile), and `aggregate_semantic_sha256` are recomputed as
#' `create_configuration_profile_reference.R` defined them, and the applied
#' differences are appended to `revision_changes`.
#'
#' Profiles in `list_profiles_new` but not in the reference are added after
#' its profiles, in the order given, and each must be declared with a
#' `<profile>` row (otherwise the function aborts naming it). A `<profile>`
#' row for a profile that is already in the reference aborts, unless
#' `revision_changes` records that profile as added by such a row (declared
#' rows stay in the changes file after they were applied). Profiles of the
#' reference that are missing from `list_profiles_new` abort: removing a
#' profile is not supported. Added profiles are not compared with any
#' reference values, so only their `<profile>` row is needed.
#' @seealso [run_configuration_generation()]
#' @examples
#' \dontrun{
#' save_configuration_profile_reference(
#'   list_reference = readRDS(path_reference),
#'   list_profiles_new = list_profiles,
#'   data_declared_changes = readr::read_csv(path_changes),
#'   path_reference = path_reference
#' )
#' }
#' @export
save_configuration_profile_reference <- function(
    list_reference,
    list_profiles_new,
    data_declared_changes,
    path_reference,
    verbose = TRUE) {
  assertthat::assert_that(
    base::is.list(list_reference),
    base::all(
      base::c("profile_ids", "semantic_hashes", "resolved_profiles") %in%
        base::names(list_reference)
    ),
    msg = "`list_reference` is not a configuration semantic reference."
  )
  assertthat::assert_that(
    base::is.list(list_profiles_new),
    msg = "`list_profiles_new` must be a list."
  )
  assertthat::assert_that(
    base::is.data.frame(data_declared_changes),
    base::all(
      base::c("change_id", "profile_id", "key_path", "issue", "rationale") %in%
        base::names(data_declared_changes)
    ),
    msg = "`data_declared_changes` does not use the declared-changes schema."
  )
  assertthat::assert_that(
    assertthat::is.string(path_reference),
    msg = "`path_reference` must be one path."
  )
  assertthat::assert_that(
    assertthat::is.flag(verbose) && !base::is.na(verbose),
    msg = "`verbose` must be TRUE or FALSE."
  )

  vec_profile_ids <-
    list_reference[["profile_ids"]]

  vec_profile_ids_removed <-
    base::setdiff(
      x = vec_profile_ids,
      y = base::names(list_profiles_new)
    )

  if (
    base::length(vec_profile_ids_removed) > 0L
  ) {
    cli::cli_abort(
      base::c(
        "`list_profiles_new` must hold every reference profile.",
        "x" = stringr::str_c(
          "Removed: ",
          stringr::str_c(vec_profile_ids_removed, collapse = ", ")
        ),
        "i" = "Removing a profile from the reference is not supported."
      ),
      class = "configuration_reference_profile_removed"
    )
  }

  vec_profile_ids_added <-
    base::setdiff(
      x = base::names(list_profiles_new),
      y = vec_profile_ids
    )

  data_declared_profiles <-
    data_declared_changes |>
    dplyr::mutate(
      dplyr::across(
        .cols = dplyr::all_of(base::c("change_id", "profile_id", "key_path")),
        .fns = base::as.character
      )
    ) |>
    dplyr::filter(
      .data[["key_path"]] == "<profile>"
    )

  data_revision_changes <-
    list_reference[["revision_changes"]]

  vec_profile_ids_applied <-
    if (
      base::is.null(data_revision_changes)
    ) {
      base::character()
    } else {
      data_revision_changes[["profile_id"]][
        data_revision_changes[["key_path"]] == "<profile>"
      ]
    }

  vec_profile_ids_declared <-
    data_declared_profiles[["profile_id"]]

  vec_profile_ids_invalid <-
    base::c(
      base::intersect(x = vec_profile_ids_declared, y = "*"),
      base::intersect(
        x = vec_profile_ids_declared,
        y = base::setdiff(
          x = vec_profile_ids,
          y = vec_profile_ids_applied
        )
      )
    )

  if (
    base::length(vec_profile_ids_invalid) > 0L
  ) {
    cli::cli_abort(
      base::c(
        "Invalid `<profile>` declaration in the reference-changes file.",
        "x" = stringr::str_c(
          vec_profile_ids_invalid,
          collapse = ", "
        ),
        "i" = "Declare only profiles that are new to the reference, by name."
      ),
      class = "configuration_reference_invalid_profile_declaration"
    )
  }

  vec_profile_ids_undeclared <-
    base::setdiff(
      x = vec_profile_ids_added,
      y = vec_profile_ids_declared
    )

  if (
    base::length(vec_profile_ids_undeclared) > 0L
  ) {
    cli::cli_abort(
      base::c(
        "Undeclared profiles added to the configuration semantic reference.",
        "x" = stringr::str_c(
          vec_profile_ids_undeclared,
          collapse = ", "
        ),
        "i" = "Declare each with the key path `<profile>` in the changes file."
      ),
      class = "configuration_reference_undeclared_profile"
    )
  }

  data_differences <-
    build_configuration_reference_diff(
      list_profiles_current = list_profiles_new[vec_profile_ids],
      list_profiles_reference =
        list_reference[["resolved_profiles"]][vec_profile_ids]
    )

  data_declared_expanded <-
    data_declared_changes |>
    dplyr::mutate(
      dplyr::across(
        .cols = dplyr::all_of(base::c("change_id", "profile_id", "key_path")),
        .fns = base::as.character
      ),
      profile_id = purrr::map(
        .x = .data[["profile_id"]],
        .f = ~ if (
          .x == "*"
        ) {
          vec_profile_ids
        } else {
          .x
        }
      )
    ) |>
    tidyr::unnest_longer(col = "profile_id")

  data_undeclared <-
    data_differences |>
    dplyr::anti_join(
      data_declared_expanded,
      by = dplyr::join_by(profile_id, key_path)
    )

  if (
    base::nrow(data_undeclared) > 0L
  ) {
    cli::cli_abort(
      base::c(
        "Undeclared changes to the configuration semantic reference.",
        "x" = stringr::str_c(
          data_undeclared[["profile_id"]],
          ": ",
          data_undeclared[["key_path"]]
        ),
        "i" = "Declare each intended change in the reference-changes file."
      ),
      class = "configuration_reference_undeclared_change"
    )
  }

  data_applied <-
    data_differences |>
    dplyr::inner_join(
      data_declared_expanded |>
        dplyr::select("change_id", "profile_id", "key_path", "issue"),
      by = dplyr::join_by(profile_id, key_path),
      relationship = "many-to-one"
    ) |>
    dplyr::mutate(applied_on = base::as.character(base::Sys.Date()))

  data_applied_profiles <-
    data_declared_profiles |>
    dplyr::filter(
      .data[["profile_id"]] %in% vec_profile_ids_added
    ) |>
    dplyr::filter(
      !base::duplicated(.data[["profile_id"]])
    ) |>
    dplyr::select("change_id", "profile_id", "key_path", "issue") |>
    dplyr::mutate(applied_on = base::as.character(base::Sys.Date()))

  vec_profile_ids_updated <-
    base::c(vec_profile_ids, vec_profile_ids_added)

  list_resolved_profiles <-
    list_profiles_new[vec_profile_ids_updated]

  vec_semantic_hashes <-
    list_resolved_profiles |>
    purrr::map_chr(
      .f = ~ digest::digest(object = .x, algo = "sha256")
    )

  list_reference_updated <- list_reference
  list_reference_updated[["profile_ids"]] <- vec_profile_ids_updated
  list_reference_updated[["resolved_profiles"]] <- list_resolved_profiles
  list_reference_updated[["semantic_hashes"]] <- vec_semantic_hashes
  list_reference_updated[["aggregate_semantic_sha256"]] <-
    digest::digest(object = list_resolved_profiles, algo = "sha256")
  list_reference_updated[["revision_changes"]] <-
    dplyr::bind_rows(
      list_reference[["revision_changes"]],
      data_applied,
      data_applied_profiles
    )

  base::dir.create(
    path = base::dirname(path_reference),
    recursive = TRUE,
    showWarnings = FALSE
  )
  base::saveRDS(
    object = list_reference_updated,
    file = path_reference,
    version = 3L
  )

  if (
    base::isTRUE(verbose)
  ) {
    cli::cli_inform(
      base::c(
        "v" = "Configuration semantic reference updated.",
        "i" = "{base::nrow(data_applied)} declared difference(s) applied.",
        "i" = "{base::length(vec_profile_ids_added)} profile(s) added."
      )
    )
  }

  return(base::invisible(list_reference_updated))
}
