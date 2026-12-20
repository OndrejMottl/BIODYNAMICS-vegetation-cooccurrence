#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#   Analyse the reproducibility ceiling of association matrices
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Reads the refit store of run_association_ceiling.R (issue #184), writes
#   the ceiling and matrix-size tables, and refits the temporal decay of
#   the covariance-unpenalised slices on ceiling-corrected similarities.
#   The profile is the first command-line argument (default
#   project_paleo_association_ceiling; the smoke profile checks the code).
#
# Settings agreed on 20 Dec 2026 (issue #184):
#   - the correction is similarity / sqrt(ceiling_1 * ceiling_2), on the
#     unpenalised slice set only (the penalised slices wait for the
#     January methods meeting, issue #238);
#   - unreplicated slices get a ceiling interpolated linearly in
#     log(site count) between the replicated slices of their continent,
#     held at the nearest measured value outside that range;
#   - ceiling uncertainty is reported as a range, not propagated;
#   - the decay fit, bootstrap and identifiability rule are those of the
#     temporal association analysis (synthesis component 06).


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

source(
  here::here("R/___setup_project___.R")
)

vec_arguments <-
  base::commandArgs(trailingOnly = TRUE)

profile_id <-
  if (
    base::length(vec_arguments) == 0L
  ) {
    "project_paleo_association_ceiling"
  } else {
    vec_arguments[[1L]]
  }

Sys.setenv(R_CONFIG_ACTIVE = profile_id)

config_association_ceiling <-
  load_active_config_value("association_ceiling")

path_store <-
  resolve_pipeline_store_path(
    pipeline_script = here::here(
      "R/Pipelines/pipeline_paleo_association_ceiling.R"
    ),
    target_store = load_active_config_value("target_store")
  )

flag_smoke <-
  stringr::str_detect(profile_id, "_smoke$")

# The smoke profile writes to the scratch folder, never to Outputs/.
path_output_tables <-
  if (
    flag_smoke
  ) {
    here::here("Data/Temp/association_ceiling_smoke")
  } else {
    here::here("Outputs/Tables")
  }

path_output_figures <-
  if (
    flag_smoke
  ) {
    here::here("Data/Temp/association_ceiling_smoke")
  } else {
    here::here("Outputs/Figures/Association_ceiling")
  }

base::dir.create(path_output_tables, showWarnings = FALSE, recursive = TRUE)
base::dir.create(path_output_figures, showWarnings = FALSE, recursive = TRUE)

tag_date <-
  base::format(base::Sys.Date(), "%Y-%m-%d")

# Identical to synthesis component 06 (temporal association decay).
list_decay_settings <-
  base::list(
    n_bootstrap = 999L,
    seed = 1234L,
    min_separation = 2000,
    min_share_bootstrap_converged = 0.9,
    min_half_lives_spanned = 2,
    vec_long_separation_range = base::c(13500, 20000),
    curve_step = 100
  )

statistic_decision <-
  purrr::chuck(config_association_ceiling, "decision_rule", "statistic")

graphical_options <-
  load_active_config_value(value = "graphical")

config_manuscript <-
  resolve_manuscript_graphical_options(graphical_options = graphical_options)


#----------------------------------------------------------#
# 1. Load the refit summaries -----
#----------------------------------------------------------#

list_store_tables <-
  base::c(
    ceiling_summary = "data_association_ceiling_summary",
    ceiling_summary_pooled = "data_association_ceiling_summary_pooled",
    matrix_size = "data_association_matrix_size_summary",
    subset_similarity = "data_association_subset_similarity",
    replicate_pairs = "data_association_replicate_pairs"
  ) |>
  purrr::map(
    .f = ~ targets::tar_read_raw(name = .x, store = path_store)
  )

# The refit records without their matrices, for provenance.
data_replicate_records <-
  targets::tar_read_raw(
    name = "data_association_replicate_records",
    store = path_store
  ) |>
  dplyr::select(
    -dplyr::any_of(base::c("vec_taxon_names", "mat_residual_correlation"))
  )

data_replicate_pairs_typed <-
  purrr::chuck(list_store_tables, "replicate_pairs") |>
  dplyr::select(
    "source_model_id",
    "record_id_1",
    "record_id_2",
    "method",
    "similarity",
    "null_upr_95"
  ) |>
  dplyr::left_join(
    data_replicate_records |>
      dplyr::select(
        "record_id",
        replicate_type_1 = "replicate_type",
        flag_converged_1 = "flag_converged"
      ),
    by = dplyr::join_by("record_id_1" == "record_id"),
    relationship = "many-to-one"
  ) |>
  dplyr::left_join(
    data_replicate_records |>
      dplyr::select(
        "record_id",
        replicate_type_2 = "replicate_type",
        flag_converged_2 = "flag_converged"
      ),
    by = dplyr::join_by("record_id_2" == "record_id"),
    relationship = "many-to-one"
  )


#----------------------------------------------------------#
# 2. Ceiling-corrected temporal decay -----
#----------------------------------------------------------#

data_temporal_pairs <-
  resolve_latest_dated_file_path(
    file_name_base = "paleo_temporal_association_pairs",
    path_directory = here::here("Outputs/Tables"),
    file_extension = "csv"
  ) |>
  readr::read_csv(show_col_types = FALSE) |>
  dplyr::rename(separation = "lag_years")

data_ceiling_slices <-
  purrr::chuck(list_store_tables, "ceiling_summary") |>
  dplyr::filter(
    .data[["model_family"]] == "paleo_temporal",
    .data[["covariance_penalty"]] == "unpenalised"
  ) |>
  dplyr::select(
    "continent_id",
    "method",
    "age",
    ceiling = "ceiling_median"
  )

vec_continents_measured <-
  base::unique(dplyr::pull(data_ceiling_slices, "continent_id"))

data_pairs_unpenalised <-
  data_temporal_pairs |>
  dplyr::filter(
    .data[["slice_set"]] == "unpenalised",
    .data[["flag_comparable"]],
    .data[["method"]] %in% dplyr::pull(data_ceiling_slices, "method"),
    .data[["continent_id"]] %in% vec_continents_measured
  )

data_pairs_corrected <-
  compute_association_ceiling_correction(
    data_pairs = data_pairs_unpenalised,
    data_ceiling_slices = data_ceiling_slices
  )

# The decay of the corrected similarities, fitted exactly as the
#   uncorrected decay of component 06.
data_corrected_decay <-
  data_pairs_corrected |>
  dplyr::mutate(
    similarity_uncorrected = .data[["similarity"]],
    similarity = .data[["similarity_corrected"]]
  ) |>
  tidyr::nest(data_pairs = -base::c("continent_id", "method")) |>
  dplyr::mutate(
    data_decay_fit = purrr::map(
      .x = .data[["data_pairs"]],
      .f = ~ fit_association_decay(
        data_pairs = .x,
        min_separation = purrr::chuck(list_decay_settings, "min_separation")
      )
    ),
    data_decay_bootstrap = purrr::map(
      .x = .data[["data_pairs"]],
      .f = ~ compute_association_bootstrap(
        data_pairs = .x,
        fit_function = fit_association_decay,
        n_bootstrap = purrr::chuck(list_decay_settings, "n_bootstrap"),
        seed = purrr::chuck(list_decay_settings, "seed"),
        min_separation = purrr::chuck(list_decay_settings, "min_separation")
      )
    ),
    data_decay_summary = purrr::pmap(
      .l = base::list(
        .data[["data_pairs"]],
        .data[["data_decay_fit"]],
        .data[["data_decay_bootstrap"]]
      ),
      .f = ~ summarise_association_decay(
        data_pairs = ..1,
        data_decay_fit = ..2,
        data_decay_bootstrap = ..3,
        min_separation = purrr::chuck(list_decay_settings, "min_separation"),
        vec_long_separation_range = purrr::chuck(
          list_decay_settings,
          "vec_long_separation_range"
        ),
        min_share_bootstrap_converged = purrr::chuck(
          list_decay_settings,
          "min_share_bootstrap_converged"
        ),
        min_half_lives_spanned = purrr::chuck(
          list_decay_settings,
          "min_half_lives_spanned"
        )
      )
    ),
    data_decay_curve = purrr::pmap(
      .l = base::list(
        .data[["data_pairs"]],
        .data[["data_decay_fit"]],
        .data[["data_decay_bootstrap"]]
      ),
      .f = ~ predict_association_decay(
        data_decay_fit = ..2,
        data_decay_bootstrap = ..3,
        vec_separation = base::seq(
          from = 0,
          to = base::max(dplyr::pull(..1, "separation")),
          by = purrr::chuck(list_decay_settings, "curve_step")
        )
      )
    )
  )

data_corrected_decay_summary <-
  data_corrected_decay |>
  dplyr::select("continent_id", "method", "data_decay_summary") |>
  tidyr::unnest(cols = "data_decay_summary") |>
  dplyr::mutate(similarity_scale = "ceiling_corrected", .after = "method")

data_uncorrected_decay_summary <-
  resolve_latest_dated_file_path(
    file_name_base = "paleo_temporal_association_decay_summary",
    path_directory = here::here("Outputs/Tables"),
    file_extension = "csv"
  ) |>
  readr::read_csv(show_col_types = FALSE) |>
  dplyr::filter(
    .data[["slice_set"]] == "unpenalised",
    .data[["continent_id"]] %in% vec_continents_measured,
    .data[["method"]] %in% dplyr::pull(data_ceiling_slices, "method")
  ) |>
  dplyr::select(-"slice_set") |>
  dplyr::mutate(similarity_scale = "uncorrected", .after = "method")

data_decay_comparison <-
  dplyr::bind_rows(
    data_uncorrected_decay_summary,
    data_corrected_decay_summary
  ) |>
  dplyr::arrange(
    .data[["continent_id"]],
    .data[["method"]],
    .data[["similarity_scale"]]
  )

data_corrected_decay_curve <-
  data_corrected_decay |>
  dplyr::select("continent_id", "method", "data_decay_curve") |>
  tidyr::unnest(cols = "data_decay_curve")


#----------------------------------------------------------#
# 3. Save the tables -----
#----------------------------------------------------------#

list_output_tables <-
  base::list(
    paleo_association_ceiling_summary = purrr::chuck(
      list_store_tables,
      "ceiling_summary"
    ),
    paleo_association_ceiling_summary_pooled = purrr::chuck(
      list_store_tables,
      "ceiling_summary_pooled"
    ),
    paleo_association_ceiling_matrix_size = purrr::chuck(
      list_store_tables,
      "matrix_size"
    ),
    paleo_association_ceiling_subset_similarity = purrr::chuck(
      list_store_tables,
      "subset_similarity"
    ),
    paleo_association_ceiling_replicate_pairs = data_replicate_pairs_typed,
    paleo_association_ceiling_replicate_records = data_replicate_records,
    paleo_association_ceiling_corrected_pairs = data_pairs_corrected,
    paleo_association_ceiling_corrected_decay_summary =
      data_decay_comparison,
    paleo_association_ceiling_corrected_decay_curve =
      data_corrected_decay_curve
  )

vec_table_files <-
  list_output_tables |>
  purrr::imap_chr(
    .f = ~ {
      path_file <-
        base::file.path(
          path_output_tables,
          stringr::str_glue("{.y}_{tag_date}.csv")
        )

      readr::write_csv(x = .x, file = path_file)

      path_file
    }
  )


#----------------------------------------------------------#
# 4. Figures -----
#----------------------------------------------------------#

vec_band_thresholds <-
  base::c(
    purrr::chuck(
      config_association_ceiling, "decision_rule", "threshold_noise"
    ),
    purrr::chuck(
      config_association_ceiling, "decision_rule", "threshold_sound"
    )
  )

# Replicate similarity per model: every two converged seed replicates
#   (points), their median (bar), the refit with the production seed
#   against the production fit (cross), and the frozen band thresholds.
data_plot_replicates <-
  data_replicate_pairs_typed |>
  dplyr::left_join(
    purrr::chuck(list_store_tables, "ceiling_summary") |>
      dplyr::distinct(
        .data[["source_model_id"]],
        .data[["model_family"]],
        .data[["covariance_penalty"]]
      ),
    by = dplyr::join_by("source_model_id"),
    relationship = "many-to-one"
  ) |>
  dplyr::mutate(
    pair_type = dplyr::case_when(
      .data[["replicate_type_1"]] == "seed" &
        .data[["replicate_type_2"]] == "seed" &
        .data[["flag_converged_1"]] &
        .data[["flag_converged_2"]] ~ "Two seed replicates",
      base::paste(
        .data[["replicate_type_1"]],
        .data[["replicate_type_2"]]
      ) %in%
        base::c(
          "production production_seed",
          "production_seed production"
        ) ~ "Production seed against production fit",
      .default = NA_character_
    ),
    model_label = stringr::str_replace_all(
      .data[["source_model_id"]],
      "_",
      " "
    )
  ) |>
  dplyr::filter(!base::is.na(.data[["pair_type"]]))

plot_replicates <-
  ggplot2::ggplot(
    data = data_plot_replicates,
    mapping = ggplot2::aes(
      x = .data[["model_label"]],
      y = .data[["similarity"]]
    )
  ) +
  ggplot2::geom_hline(
    yintercept = vec_band_thresholds,
    linetype = "dashed",
    colour = "grey50",
    linewidth = 0.4
  ) +
  ggplot2::geom_point(
    data = dplyr::filter(
      data_plot_replicates,
      .data[["pair_type"]] == "Two seed replicates"
    ),
    mapping = ggplot2::aes(colour = .data[["covariance_penalty"]]),
    position = ggplot2::position_jitter(width = 0.15, height = 0, seed = 1),
    size = 0.8,
    alpha = 0.6
  ) +
  ggplot2::stat_summary(
    data = dplyr::filter(
      data_plot_replicates,
      .data[["pair_type"]] == "Two seed replicates"
    ),
    fun = stats::median,
    geom = "crossbar",
    width = 0.5,
    linewidth = 0.3
  ) +
  ggplot2::geom_point(
    data = dplyr::filter(
      data_plot_replicates,
      .data[["pair_type"]] == "Production seed against production fit"
    ),
    shape = 4,
    size = 2
  ) +
  ggplot2::facet_wrap(facets = "method", ncol = 1) +
  ggplot2::scale_colour_manual(
    values = base::c(
      unpenalised = build_manuscript_palette(domain = "covariance_penalty")[[
        "both_unpenalised"
      ]],
      penalised = build_manuscript_palette(domain = "covariance_penalty")[[
        "both_penalised"
      ]]
    ),
    name = "Covariance penalty"
  ) +
  ggplot2::coord_flip() +
  ggplot2::labs(
    x = NULL,
    y = "Similarity of residual association matrices"
  ) +
  build_manuscript_theme(base_size = 9)

# Uncorrected and ceiling-corrected similarity of the unpenalised slice
#   pairs against lag, on the decision statistic, with the corrected
#   decay curve.
data_plot_decay_points <-
  data_pairs_corrected |>
  dplyr::filter(.data[["method"]] == statistic_decision) |>
  tidyr::pivot_longer(
    cols = base::c("similarity", "similarity_corrected"),
    names_to = "similarity_scale",
    values_to = "similarity_value"
  ) |>
  dplyr::mutate(
    similarity_scale = dplyr::if_else(
      .data[["similarity_scale"]] == "similarity",
      "Uncorrected",
      "Ceiling-corrected"
    )
  )

plot_corrected_decay <-
  ggplot2::ggplot(
    data = data_plot_decay_points,
    mapping = ggplot2::aes(
      x = .data[["separation"]] / 1000,
      y = .data[["similarity_value"]]
    )
  ) +
  ggplot2::geom_point(
    mapping = ggplot2::aes(colour = .data[["similarity_scale"]]),
    size = 0.6,
    alpha = 0.5
  ) +
  ggplot2::geom_ribbon(
    data = dplyr::filter(
      data_corrected_decay_curve,
      .data[["method"]] == statistic_decision
    ),
    mapping = ggplot2::aes(
      x = .data[["separation"]] / 1000,
      ymin = .data[["lwr_95"]],
      ymax = .data[["upr_95"]]
    ),
    inherit.aes = FALSE,
    fill = "grey60",
    alpha = 0.3
  ) +
  ggplot2::geom_line(
    data = dplyr::filter(
      data_corrected_decay_curve,
      .data[["method"]] == statistic_decision
    ),
    mapping = ggplot2::aes(
      x = .data[["separation"]] / 1000,
      y = .data[["similarity_fitted"]]
    ),
    inherit.aes = FALSE,
    linewidth = 0.6
  ) +
  ggplot2::facet_wrap(
    facets = "continent_id",
    labeller = ggplot2::as_labeller(
      base::c(europe = "Europe", america = "North America")
    )
  ) +
  ggplot2::scale_colour_manual(
    values = base::c(
      "Uncorrected" = "grey60",
      "Ceiling-corrected" = "black"
    ),
    name = NULL
  ) +
  ggplot2::labs(
    x = "Lag between time slices (kyr)",
    y = stringr::str_glue("Similarity ({statistic_decision})")
  ) +
  build_manuscript_theme(base_size = 9)

vec_figure_files <-
  base::list(
    association_ceiling_replicates = plot_replicates,
    association_ceiling_corrected_decay = plot_corrected_decay
  ) |>
  purrr::imap(
    .f = ~ save_manuscript_figure(
      plot = .x +
        ggview::canvas(
          width = config_manuscript[["width"]],
          height = config_manuscript[["height"]],
          units = config_manuscript[["units"]],
          dpi = config_manuscript[["review_dpi"]],
          bg = graphical_options[["bg"]]
        ),
      file_base = base::file.path(
        path_output_figures,
        stringr::str_glue("{.y}_{tag_date}")
      ),
      graphical_options = graphical_options
    )
  ) |>
  purrr::list_c()


#----------------------------------------------------------#
# 5. Report -----
#----------------------------------------------------------#

cli::cli_inform(
  c(
    "v" = "Saved {base::length(vec_table_files)} tables and
    {base::length(vec_figure_files)} figure files.",
    "i" = "Tables: {path_output_tables}",
    "i" = "Figures: {path_output_figures}"
  )
)

print(
  purrr::chuck(list_store_tables, "ceiling_summary_pooled"),
  n = Inf,
  width = Inf
)

print(
  dplyr::select(
    data_decay_comparison,
    "continent_id",
    "method",
    "similarity_scale",
    "s0",
    "floor",
    "half_life",
    "half_life_lwr_95",
    "half_life_upr_95",
    "flag_identifiable"
  ),
  n = Inf,
  width = Inf
)
