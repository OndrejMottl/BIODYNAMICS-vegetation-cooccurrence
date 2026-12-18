#' @title Diagnose Freshness of One Model Targets Store
#' @description
#' Lists the targets of one existing store that would rerun under the current
#' code and configuration, without building any target.
#' @param pipeline_script
#' Path to the pipeline definition that owns the store.
#' @param store_path
#' Path to the targets store.
#' @param profile_id
#' Configuration profile used to define the pipeline (`R_CONFIG_ACTIVE`).
#' @param data_manifest
#' Optional manifest with `name`, `command`, and `cue_mode` columns. When
#' `NULL` it is read with `manifest_function`. Pass a cached manifest to
#' inspect many stores of one pipeline and profile cheaply.
#' @param data_edges
#' Optional target-only network edges with `from` and `to` columns. When
#' `NULL` they are read with `network_function`.
#' @param manifest_function,network_function,outdated_function
#' Injectable `{targets}` inspection functions.
#' @param read_target_function
#' Injectable cached-target reader used for configuration comparisons.
#' @param load_metadata_function
#' Injectable metadata reader returning `name` and `error` columns.
#' @param error_mode
#' The pipeline's `error` option (`targets::tar_option_get("error")` after
#' the pipeline is defined). Under `"null"` a failing target returns `NULL`
#' and downstream targets are built on that value by design, so models
#' downstream of a failing target are only flagged under other modes.
#' @return
#' A tibble with columns `store_path`, `target_name`, `finding_type`,
#' `flag_blocking`, and `detail`. It has zero rows when every target is
#' current. Finding types:
#' \itemize{
#'   \item `store_missing` (not blocking): the store does not exist.
#'   \item `missing_metadata`: a pipeline target was never built.
#'   \item `config_changed`: an always-cued `config_*` target would return a
#'     different value.
#'   \item `outdated`: a target would rerun; includes targets downstream of a
#'     changed configuration or of a never-built target.
#'   \item `errored_expected` (not blocking) and `errored_unexpected`: cached
#'     errors classified with [classify_sjsdm_unit_pipeline_error()].
#'   \item `built_on_failed_upstream`: a built model target (`mod_*`), or a
#'     target built from one, downstream of a target that now fails; `detail`
#'     names the failing upstream target(s).
#'   \item `always_cued_not_evaluated` (not blocking): other always-cued
#'     targets, which `{targets}` reruns on every build by design.
#'   \item `infeasible_unit_not_evaluated` (not blocking): a
#'     `missing_metadata`, `config_changed` or `outdated` target of a wholly
#'     infeasible unit from which no model can be built (see Details);
#'     `detail` holds the reason code.
#' }
#' @details
#' The method mirrors [validate_sjsdm_cv_preparation_freshness()]. Always-cued
#' `config_*` commands are re-evaluated in a private environment with the
#' store's cached dependencies, and [resolve_scale_id_from_store()] bound to
#' this store, then compared with the cached value. All other built targets
#' are checked in one `tar_outdated(shortcut = TRUE)` call, so unchanged
#' always-cued configuration does not propagate false positives, while a
#' genuinely outdated target still marks the named targets downstream of it.
#' Targets downstream of errored targets that were never built are attributed
#' to the error rather than reported as missing.
#'
#' Under `error = "continue"` a target downstream of a failing target can
#' still be built from the last successful value of that target, for example
#' a model fitted on an eigenvector basis whose rebuild now fails. Such a
#' model, and every target built from it, rests on a value that no longer
#' holds and is reported as `built_on_failed_upstream`. Built non-model
#' targets downstream of an error are not reported, as they cannot enter a
#' result without a model.
#'
#' A unit is wholly infeasible when all its cached errors are classified as
#' expected, it holds no successfully built model target (`mod_*`) other
#' than models reported as `built_on_failed_upstream`, and at
#' least one registered root error (an error that
#' [classify_sjsdm_unit_pipeline_error()] accepts as expected on its own) has
#' no upstream target that is missing, outdated, or a changed configuration.
#' Cascade errors do not count as roots, and an older root error with an
#' outdated input does not outweigh a root error on current inputs. In such a
#' unit, a missing, outdated or changed target whose downstream models
#' (`mod_*`) are all downstream of a root error on current inputs, or have
#' failed themselves, cannot enter any result and is reported as
#' `infeasible_unit_not_evaluated`. Other findings stay blocking: a model on a
#' branch that the failing check does not stop was simply never built, and
#' models built on a failing target stay reported. When every root error has
#' an outdated input, all findings stay blocking, because the infeasibility
#' verdict itself may be out of date. A change to the code of the failing
#' check itself is not detected by this rule.
#' @seealso [load_model_store_index()], [apply_model_store_freshness_ledger()]
#' @examples
#' \dontrun{
#' diagnose_model_store_freshness(
#'   pipeline_script = "R/Pipelines/pipeline_paleo_temporal.R",
#'   store_path = "Data/targets/paleo_temporal_europe/pipeline_paleo_temporal",
#'   profile_id = "project_paleo_temporal_europe"
#' )
#' }
#' @export
diagnose_model_store_freshness <- function(
    pipeline_script,
    store_path,
    profile_id,
    data_manifest = NULL,
    data_edges = NULL,
    manifest_function = targets::tar_manifest,
    network_function = targets::tar_network,
    outdated_function = targets::tar_outdated,
    read_target_function = targets::tar_read_raw,
    load_metadata_function = targets::tar_meta,
    error_mode = "continue") {
  assertthat::assert_that(
    assertthat::is.string(pipeline_script),
    assertthat::is.string(store_path),
    assertthat::is.string(profile_id),
    base::nzchar(profile_id),
    msg = "Supply one pipeline script, store path, and profile identifier."
  )

  if (
    !base::dir.exists(store_path)
  ) {
    res_missing <-
      tibble::tibble(
        store_path = store_path,
        target_name = NA_character_,
        finding_type = "store_missing",
        flag_blocking = FALSE,
        detail = NA_character_
      )
    return(res_missing)
  }

  assertthat::assert_that(
    assertthat::is.string(error_mode),
    msg = "`error_mode` must be one string."
  )

  withr::local_envvar(R_CONFIG_ACTIVE = profile_id)

  data_manifest_used <-
    if (
      base::is.null(data_manifest)
    ) {
      manifest_function(
        script = pipeline_script,
        fields = tidyselect::all_of(base::c("name", "command", "cue_mode")),
        callr_function = NULL
      )
    } else {
      data_manifest
    }
  data_edges_used <-
    if (
      base::is.null(data_edges)
    ) {
      list_network <-
        network_function(
          script = pipeline_script,
          store = store_path,
          targets_only = TRUE,
          outdated = FALSE,
          callr_function = NULL
        )
      list_network[["edges"]]
    } else {
      data_edges
    }

  assertthat::assert_that(
    base::all(
      base::c("name", "command", "cue_mode") %in%
        base::names(data_manifest_used)
    ),
    base::all(base::c("from", "to") %in% base::names(data_edges_used)),
    msg = "The manifest or network edges do not use the required columns."
  )

  graph_targets <-
    igraph::graph_from_data_frame(
      d = data_edges_used |>
        dplyr::select("from", "to"),
      directed = TRUE,
      vertices = base::union(
        data_manifest_used[["name"]],
        base::c(data_edges_used[["from"]], data_edges_used[["to"]])
      )
    )

  data_metadata <-
    load_metadata_function(
      store = store_path,
      fields = base::c("name", "error")
    )
  vec_cached <-
    data_metadata[["name"]]
  data_errors <-
    data_metadata |>
    dplyr::filter(
      .data[["name"]] %in% data_manifest_used[["name"]],
      !base::is.na(.data[["error"]]),
      base::nzchar(.data[["error"]])
    )

  # Targets downstream of an errored target are skipped, not built, under
  #   error = "continue"/"null"; attribute them to the error instead.
  vec_error_descendants <-
    data_errors[["name"]] |>
    purrr::map(
      .f = ~ igraph::subcomponent(graph_targets, v = .x, mode = "out") |>
        base::names()
    ) |>
    purrr::list_c(ptype = base::character()) |>
    base::unique() |>
    base::setdiff(data_errors[["name"]])
  vec_missing <-
    data_manifest_used[["name"]] |>
    base::setdiff(vec_cached) |>
    base::setdiff(vec_error_descendants)

  # Under error = "continue" a descendant of a failing target may still have
  #   been built from that target's last successful value. Models built so,
  #   and targets built from those models, rest on a value that no longer
  #   holds.
  vec_built_error_descendants <-
    if (
      base::identical(error_mode, "null")
    ) {
      base::character()
    } else {
      vec_error_descendants |>
        base::intersect(vec_cached) |>
        base::intersect(data_manifest_used[["name"]])
    }
  vec_models_on_failed <-
    vec_built_error_descendants |>
    purrr::keep(
      .p = ~ stringr::str_starts(
        string = .x,
        pattern = "mod_"
      )
    )
  vec_built_on_failed <-
    vec_models_on_failed |>
    purrr::map(
      .f = ~ igraph::subcomponent(
        graph = graph_targets,
        v = .x,
        mode = "out"
      ) |>
        base::names()
    ) |>
    purrr::list_c(ptype = base::character()) |>
    base::unique() |>
    base::intersect(vec_built_error_descendants)
  vec_failed_upstream <-
    vec_built_on_failed |>
    purrr::map_chr(
      .f = ~ igraph::subcomponent(
        graph = graph_targets,
        v = .x,
        mode = "in"
      ) |>
        base::names() |>
        base::intersect(data_errors[["name"]]) |>
        base::sort(method = "radix") |>
        stringr::str_c(collapse = "; ")
    )

  data_findings_errors <-
    if (
      base::nrow(data_errors) > 0L
    ) {
      list_error_class <-
        classify_sjsdm_unit_pipeline_error(
          data_target_errors = data_errors |>
            dplyr::select("name", "error")
        )
      flag_expected <-
        base::identical(list_error_class[["status"]], "expected_infeasible")
      tibble::tibble(
        store_path = store_path,
        target_name = data_errors[["name"]],
        finding_type = if (
          flag_expected
        ) {
          "errored_expected"
        } else {
          "errored_unexpected"
        },
        flag_blocking = !flag_expected,
        detail = if (
          flag_expected
        ) {
          base::as.character(list_error_class[["reason_code"]])
        } else {
          data_errors[["error"]]
        }
      )
    } else {
      NULL
    }

  data_always <-
    data_manifest_used |>
    dplyr::filter(.data[["cue_mode"]] == "always")
  vec_configuration_names <-
    data_always[["name"]][
      stringr::str_starts(data_always[["name"]], "config_")
    ] |>
    base::intersect(vec_cached)
  vec_other_always <-
    data_always[["name"]] |>
    base::setdiff(vec_configuration_names) |>
    base::setdiff(vec_missing)

  # Evaluate only tracked read-only configuration expressions, never data
  #   preparation or model commands. Store-dependent helpers are bound to the
  #   inspected store, as tar_path_store() is not set outside tar_make().
  environment_config <-
    base::new.env(parent = base::globalenv())
  scale_id <-
    resolve_scale_id_from_store(store = store_path)
  environment_config[["resolve_scale_id_from_store"]] <-
    purrr::partial(resolve_scale_id_from_store, store = store_path)
  if (
    base::exists(
      "load_model_tuning_parameter_for_scale_and_resolution",
      mode = "function"
    )
  ) {
    environment_config[[
      "load_model_tuning_parameter_for_scale_and_resolution"
    ]] <-
      purrr::partial(
        load_model_tuning_parameter_for_scale_and_resolution,
        scale_id = scale_id
      )
  }

  vec_configuration_changes <-
    vec_configuration_names |>
    purrr::keep(
      .p = function(target_name) {
        command_text <-
          data_always[["command"]][data_always[["name"]] == target_name][[1L]]
        vec_dependencies <-
          data_edges_used[["from"]][data_edges_used[["to"]] == target_name] |>
          base::intersect(data_manifest_used[["name"]])
        flag_same <-
          base::tryCatch(
            expr = {
              for (
                dependency_name in vec_dependencies
              ) {
                base::assign(
                  x = dependency_name,
                  value = read_target_function(
                    name = dependency_name,
                    store = store_path
                  ),
                  envir = environment_config
                )
              }
              base::identical(
                base::eval(
                  base::parse(text = command_text),
                  envir = environment_config
                ),
                read_target_function(name = target_name, store = store_path)
              )
            },
            error = function(error_condition) FALSE
          )
        return(!flag_same)
      }
    )

  # Shortcut inspection cannot bootstrap a target whose upstream target has
  #   no record, so everything downstream of an unbuilt target is reported
  #   as outdated directly.
  vec_missing_descendants <-
    vec_missing |>
    purrr::map(
      .f = ~ igraph::subcomponent(graph_targets, v = .x, mode = "out") |>
        base::names()
    ) |>
    purrr::list_c(ptype = base::character()) |>
    base::unique() |>
    base::intersect(data_manifest_used[["name"]]) |>
    base::setdiff(vec_missing) |>
    base::setdiff(data_always[["name"]])

  vec_inspected <-
    data_manifest_used[["name"]] |>
    base::setdiff(data_always[["name"]]) |>
    base::setdiff(vec_missing) |>
    base::setdiff(vec_missing_descendants) |>
    base::setdiff(vec_error_descendants) |>
    base::setdiff(data_errors[["name"]])

  vec_outdated_direct <-
    if (
      base::length(vec_inspected) > 0L
    ) {
      outdated_function(
        names = tidyselect::all_of(vec_inspected),
        shortcut = TRUE,
        reporter = "silent",
        script = pipeline_script,
        store = store_path,
        callr_function = NULL
      )
    } else {
      base::character()
    }

  vec_outdated_config_descendants <-
    vec_configuration_changes |>
    purrr::map(
      .f = ~ igraph::subcomponent(graph_targets, v = .x, mode = "out") |>
        base::names()
    ) |>
    purrr::list_c(ptype = base::character()) |>
    base::unique() |>
    base::intersect(data_manifest_used[["name"]]) |>
    base::setdiff(data_always[["name"]])

  vec_outdated <-
    vec_outdated_direct |>
    base::union(vec_outdated_config_descendants) |>
    base::union(vec_missing_descendants) |>
    base::setdiff(vec_missing)

  # A wholly infeasible unit stops at its failing data check. When that check
  #   ran on current inputs and no model was ever fitted, a target from which
  #   every model is built only through that check cannot enter any result.
  # A registered root is an error that is classified as expected on its own;
  #   cascade errors are not.
  vec_is_root <-
    base::seq_len(base::nrow(data_errors)) |>
    purrr::map_lgl(
      .f = ~ base::identical(
        classify_sjsdm_unit_pipeline_error(
          data_target_errors = data_errors[.x, base::c("name", "error")]
        )[["status"]],
        "expected_infeasible"
      )
    )
  vec_root_errors <-
    data_errors[["name"]][vec_is_root]
  vec_stale <-
    vec_missing |>
    base::union(vec_configuration_changes) |>
    base::union(vec_outdated)
  vec_current_roots <-
    vec_root_errors |>
    purrr::keep(
      .p = ~ igraph::subcomponent(
        graph = graph_targets,
        v = .x,
        mode = "in"
      ) |>
        base::names() |>
        base::setdiff(.x) |>
        base::intersect(vec_stale) |>
        base::length() == 0L
    )
  vec_models_built <-
    vec_cached |>
    base::setdiff(data_errors[["name"]]) |>
    base::intersect(data_manifest_used[["name"]]) |>
    purrr::keep(
      .p = ~ stringr::str_starts(
        string = .x,
        pattern = "mod_"
      )
    ) |>
    base::setdiff(vec_built_on_failed)
  flag_infeasible_unit <-
    !base::is.null(data_findings_errors) &&
    !base::any(data_findings_errors[["flag_blocking"]]) &&
    base::length(vec_models_built) == 0L &&
    base::length(vec_current_roots) > 0L

  # Only a target whose downstream models all sit behind a current root, or
  #   have failed themselves, is relaxed; a model on a branch that the
  #   failing check does not stop stays blocking.
  vec_behind_current_root <-
    vec_current_roots |>
    purrr::map(
      .f = ~ igraph::subcomponent(
        graph = graph_targets,
        v = .x,
        mode = "out"
      ) |>
        base::names()
    ) |>
    purrr::list_c(ptype = base::character()) |>
    base::unique()
  vec_relaxed <-
    if (
      flag_infeasible_unit
    ) {
      vec_stale |>
        base::setdiff(data_errors[["name"]]) |>
        purrr::keep(
          .p = ~ igraph::subcomponent(
            graph = graph_targets,
            v = .x,
            mode = "out"
          ) |>
            base::names() |>
            purrr::keep(
              .p = function(target_name) {
                stringr::str_starts(
                  string = target_name,
                  pattern = "mod_"
                )
              }
            ) |>
            base::setdiff(data_errors[["name"]]) |>
            base::setdiff(vec_behind_current_root) |>
            base::length() == 0L
        )
    } else {
      base::character()
    }

  # In a wholly infeasible unit, errored targets are reported as errors only.
  vec_not_listed <-
    if (
      flag_infeasible_unit
    ) {
      vec_relaxed |>
        base::union(data_errors[["name"]])
    } else {
      base::character()
    }

  data_findings_built_on_failed <-
    tibble::tibble(
      store_path = store_path,
      target_name = vec_built_on_failed,
      finding_type = "built_on_failed_upstream",
      flag_blocking = TRUE,
      detail = vec_failed_upstream
    )
  data_findings_relaxed <-
    tibble::tibble(
      store_path = store_path,
      target_name = vec_relaxed,
      finding_type = "infeasible_unit_not_evaluated",
      flag_blocking = FALSE,
      detail = if (
        flag_infeasible_unit
      ) {
        data_findings_errors[["detail"]][[1L]]
      } else {
        NA_character_
      }
    )

  data_findings_targets <-
    tibble::tibble(
      finding_type = base::c(
        "missing_metadata",
        "config_changed",
        "outdated",
        "always_cued_not_evaluated"
      ),
      flag_blocking = base::c(TRUE, TRUE, TRUE, FALSE),
      target_name = base::list(
        vec_missing |>
          base::setdiff(vec_not_listed),
        vec_configuration_changes |>
          base::setdiff(vec_not_listed),
        vec_outdated |>
          base::setdiff(vec_not_listed),
        vec_other_always
      )
    ) |>
    tidyr::unnest_longer(
      col = "target_name",
      ptype = base::character()
    ) |>
    dplyr::mutate(
      store_path = store_path,
      detail = NA_character_
    ) |>
    dplyr::bind_rows(
      data_findings_built_on_failed,
      data_findings_relaxed
    )

  res <-
    dplyr::bind_rows(
      data_findings_targets,
      data_findings_errors
    ) |>
    dplyr::select(
      "store_path",
      "target_name",
      "finding_type",
      "flag_blocking",
      "detail"
    ) |>
    dplyr::arrange(.data[["finding_type"]], .data[["target_name"]])

  return(res)
}
