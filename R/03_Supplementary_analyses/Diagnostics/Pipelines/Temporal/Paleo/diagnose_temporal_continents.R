#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#       Diagnose temporal pipeline convergence: all continents
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Checks pipeline status, convergence, and model R^2 for every
#   time slice across all continental temporal configurations.
# Continental configurations are derived from spatial_grid.csv
#   (scale == "continental"), mapped to config names as
#   project_paleo_temporal_{scale_id} (e.g. project_paleo_temporal_europe).
# Slices are the profile's modelled-slice window
#   (`temporal_slices.age_window`), as in pipeline_paleo_temporal.R; slices
#   the profile excludes are listed as `excluded_in_configuration`.
# Requires that the temporal fitting runners (03_Model_fitting components
#   07-09) have been executed (pipeline_paleo_temporal.R).


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

source(
  here::here("R/___setup_project___.R")
)


#----------------------------------------------------------#
# 1. Build continental configuration inventory -----
#----------------------------------------------------------#

data_continents <-
  load_continental_spatial_grid_rows(
    path_spatial_grid = here::here("Data/Input/spatial_grid.csv")
  ) |>
  dplyr::select(scale_id) |>
  dplyr::mutate(
    config_name = base::paste0("project_paleo_temporal_", scale_id),
    store_path = purrr::map_chr(
      .x = config_name,
      .f = ~ resolve_pipeline_store_path(
        pipeline_script = "R/Pipelines/pipeline_paleo_temporal.R",
        target_store = load_config_value(
          config_id = .x,
          value = "target_store"
        )
      )
    ),
    store_exists = fs::dir_exists(store_path)
  )

base::message(
  "Continental configurations found: ",
  data_continents |>
    dplyr::pull("config_name") |>
    stringr::str_c(collapse = ", ")
)

vec_configs_with_stores <-
  data_continents |>
  dplyr::filter(.data[["store_exists"]]) |>
  dplyr::pull("config_name")

base::message(
  "Stores present: ",
  stringr::str_c(vec_configs_with_stores, collapse = ", ")
)


#----------------------------------------------------------#
# 2. Diagnose per continent -----
#----------------------------------------------------------#

purrr::pwalk(
  .l = list(
    scale_id = dplyr::pull(data_continents, "scale_id"),
    config_name = dplyr::pull(data_continents, "config_name"),
    store_path = dplyr::pull(data_continents, "store_path"),
    store_exists = dplyr::pull(data_continents, "store_exists")
  ),
  .f = function(
      scale_id,
      config_name,
      store_path,
      store_exists) {
    base::message(
      "\n", base::strrep("=", 60),
      "\nCONTINENT: ", config_name,
      "\n", base::strrep("=", 60)
    )

    if (
      isFALSE(store_exists)
    ) {
      base::warning(
        "Target store not found for '", config_name, "': ", store_path,
        "\nSkipping. Run the temporal fitting runner for '",
        scale_id, "' first."
      )
      return(invisible(NULL))
    }

    Sys.setenv(R_CONFIG_ACTIVE = config_name)

    graphical_options <-
      load_active_config_value("graphical")


    #--------------------------------------------------#
    ## 2.1. Build time-slice inventory -----
    #--------------------------------------------------#

    # The modelled-slice window, not `vegvault_data.age_lim` (the
    #   extraction range), defines the slices the pipeline builds.
    n_time_step <-
      load_active_config_value(c("data_processing", "time_step"))

    data_to_map_age <-
      load_temporal_slice_ages(
        config_id = config_name,
        flag_modelled_only = FALSE
      ) |>
      dplyr::mutate(
        target_name = stringr::str_glue(
          "list_jsdm_evaluation_fitted_{age_name}"
        )
      )

    vec_ages <-
      data_to_map_age |>
      dplyr::pull("age")

    base::message(
      "Time slices: ",
      base::nrow(data_to_map_age),
      " (", base::min(vec_ages), "\u2013",
      base::max(vec_ages), " yr BP by ", n_time_step, " yr)"
    )


    #--------------------------------------------------#
    ## 2.2. Pipeline status overview -----
    #--------------------------------------------------#

    data_tar_meta <-
      targets::tar_meta(
        fields = c("name", "error"),
        store = store_path
      )

    vec_completed_target_names <-
      data_tar_meta |>
      dplyr::pull("name")

    data_slice_status <-
      data_to_map_age |>
      dplyr::left_join(
        data_tar_meta |>
          dplyr::filter(
            stringr::str_detect(
              string = name,
              pattern = "^list_jsdm_evaluation_fitted_timeslice_"
            )
          ) |>
          dplyr::rename(target_name = name),
        by = dplyr::join_by(target_name)
      ) |>
      dplyr::mutate(
        status = dplyr::case_when(
          !flag_modelled ~ "excluded_in_configuration",
          !base::is.na(error) ~ "failed",
          base::is.na(error) &
            target_name %in% vec_completed_target_names ~
            "successful",
          .default = "not_run"
        )
      )

    data_status_overview <-
      data_slice_status |>
      dplyr::group_by(status) |>
      dplyr::summarise(
        n = dplyr::n(),
        ages = base::paste(age, collapse = ", "),
        .groups = "drop"
      ) |>
      dplyr::arrange(
        base::match(
          status,
          c("successful", "failed", "not_run", "excluded_in_configuration")
        )
      )

    base::message("\n--- Pipeline status overview ---")
    print(data_status_overview)

    data_slices_successful <-
      data_slice_status |>
      dplyr::filter(status == "successful")

    data_slices_failed <-
      data_slice_status |>
      dplyr::filter(status == "failed")


    #--------------------------------------------------#
    ## 2.3. Error analysis (failed slices) -----
    #--------------------------------------------------#

    if (
      base::nrow(data_slices_failed) > 0L
    ) {
      base::message("\n--- Errors in failed slices ---")

      data_errors <-
        data_slices_failed |>
        dplyr::select(age, age_name, target_name, error) |>
        dplyr::arrange(age)

      print(data_errors, n = Inf)
    } else {
      base::message("\nNo failed slices.")
    }

    if (
      base::nrow(data_slices_successful) == 0L
    ) {
      base::message(
        "No successful fitted model-evaluation targets for '",
        config_name, "'. Skipping metrics."
      )
      return(invisible(NULL))
    }


    #--------------------------------------------------#
    ## 2.4. Read model evaluation targets -----
    #--------------------------------------------------#

    vec_successful_age_names <-
      data_slices_successful |>
      dplyr::pull(age_name)

    list_model_evaluation_main <-
      data_slices_successful |>
      dplyr::pull(target_name) |>
      purrr::set_names(vec_successful_age_names) |>
      purrr::map(
        .f = purrr::possibly(
          ~ targets::tar_read_raw(
            name = .x,
            store = store_path
          ),
          otherwise = NULL
        )
      )

    # Slices without a main-route model may rely on the low-coverage model;
    #   its evaluation target holds NULL when no low-coverage fit was made.
    list_model_evaluation_low_coverage <-
      vec_successful_age_names |>
      purrr::set_names() |>
      purrr::map(
        .f = ~ {
          target_name_low_coverage <-
            stringr::str_c("list_low_coverage_jsdm_evaluation_fitted_", .x)
          if (
            !target_name_low_coverage %in% vec_completed_target_names
          ) {
            return(NULL)
          }
          base::tryCatch(
            expr = targets::tar_read_raw(
              name = target_name_low_coverage,
              store = store_path
            ),
            error = function(condition) NULL
          )
        }
      )

    vec_low_coverage_age_names <-
      vec_successful_age_names[
        purrr::map_lgl(list_model_evaluation_main, base::is.null) &
          !purrr::map_lgl(list_model_evaluation_low_coverage, base::is.null)
      ]

    list_model_evaluation <-
      purrr::map2(
        .x = list_model_evaluation_main,
        .y = list_model_evaluation_low_coverage,
        .f = ~ {
          if (
            base::is.null(.x)
          ) {
            return(.y)
          }
          return(.x)
        }
      ) |>
      purrr::compact()

    if (
      base::length(list_model_evaluation) == 0L
    ) {
      base::message(
        "No fitted model-evaluation targets readable for '", config_name,
        "'. Skipping metrics."
      )
      return(invisible(NULL))
    }


    #--------------------------------------------------#
    ## 2.5. Convergence metrics -----
    #--------------------------------------------------#

    base::message("\n--- Convergence metrics ---")

    data_convergence_summary <-
      list_model_evaluation |>
      purrr::imap(
        .f = ~ tibble::tibble(
          age_name = .y,
          linear_trend_slope = purrr::chuck(
            .x, "list_convergence_diagnostics", "linear_trend_slope"
          ),
          median_diff = purrr::chuck(
            .x, "list_convergence_diagnostics", "median_diff"
          )
        )
      ) |>
      purrr::list_rbind() |>
      dplyr::mutate(
        model_source = dplyr::if_else(
          age_name %in% vec_low_coverage_age_names,
          "low_coverage",
          "main"
        ),
        # Thresholds per diagnose_jsdm_convergence() documentation:
        #   slope < 0.01 and diff < 1 indicate convergence.
        converged = linear_trend_slope < 0.01 & median_diff < 1
      ) |>
      dplyr::left_join(
        data_to_map_age |>
          dplyr::select(age_name, age),
        by = dplyr::join_by(age_name)
      ) |>
      dplyr::select(
        age,
        age_name,
        model_source,
        linear_trend_slope,
        median_diff,
        converged
      ) |>
      dplyr::arrange(age)

    print(data_convergence_summary, n = Inf)

    vec_non_converged_ages <-
      data_convergence_summary |>
      dplyr::filter(!converged) |>
      dplyr::pull(age)

    if (
      base::length(vec_non_converged_ages) == 0L
    ) {
      base::message("All evaluated slices have converged.")
    } else {
      base::message(
        "Non-converged slices (yr BP): ",
        base::paste(vec_non_converged_ages, collapse = ", ")
      )
    }


    #--------------------------------------------------#
    ## 2.6. Model R^2 summary -----
    #--------------------------------------------------#

    base::message("\n--- Model R\u00b2 per slice ---")

    data_model_r2 <-
      list_model_evaluation |>
      purrr::imap(
        .f = ~ {
          vec_r2 <-
            purrr::chuck(.x, "vec_model_metrics")
          tibble::tibble(
            age_name = .y,
            R2_McFadden = vec_r2["r2_mcfadden"],
            R2_Nagelkerke = vec_r2["r2_nagelkerke"]
          )
        }
      ) |>
      purrr::list_rbind() |>
      dplyr::left_join(
        data_to_map_age |>
          dplyr::select(age_name, age),
        by = dplyr::join_by(age_name)
      ) |>
      dplyr::select(age, R2_McFadden, R2_Nagelkerke) |>
      dplyr::arrange(age)

    print(data_model_r2, n = Inf)

    data_model_r2_summary <-
      data_model_r2 |>
      dplyr::summarise(
        mean_McFadden = mean(R2_McFadden, na.rm = TRUE),
        mean_Nagelkerke = mean(R2_Nagelkerke, na.rm = TRUE),
        min_Nagelkerke = min(R2_Nagelkerke, na.rm = TRUE),
        max_Nagelkerke = max(R2_Nagelkerke, na.rm = TRUE)
      )

    base::message("\nR\u00b2 summary across all evaluated slices:")
    print(data_model_r2_summary)


    #--------------------------------------------------#
    ## 2.7. Convergence plots grid -----
    #--------------------------------------------------#

    list_convergence_plots <-
      list_model_evaluation |>
      purrr::imap(
        .f = ~ {
          slice_age <-
            data_to_map_age |>
            dplyr::filter(age_name == .y) |>
            dplyr::pull(age)

          purrr::chuck(.x, "list_convergence_diagnostics", "convergence_plot") +
            ggplot2::labs(
              subtitle = base::paste0(slice_age, " yr BP"),
              title = NULL
            ) +
            ggplot2::theme(
              axis.title = ggplot2::element_blank()
            )
        }
      )

    n_slices <-
      base::length(list_convergence_plots)

    n_cols <-
      base::min(3L, n_slices)

    cowplot::plot_grid(
      plotlist = list_convergence_plots,
      ncol = n_cols
    ) +
      ggview::canvas(
        width = graphical_options[["width"]] * 2,
        height = graphical_options[["height"]] * 4,
        units = graphical_options[["units"]],
        dpi = graphical_options[["dpi"]]
      )
  }
)
