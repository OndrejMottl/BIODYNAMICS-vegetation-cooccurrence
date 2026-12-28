#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#      Analyse the speed of change of plant associations
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Measures how fast the residual associations between plant genera changed
#   from 11 to 1 cal ka BP in Europe and North America, from refits of the
#   fossil temporal models on two groups of sites that share no site.
#   Slices are compared only between the groups, because slices share most
#   of their sites, and chance patterns at shared sites make slices close
#   in time look alike.
# Measures:
#   - similarity_retained (main): similarity of slices 5 kyr apart,
#     divided by the agreement of the two groups about the same slice;
#   - speed: loss rate per kyr, from a Gaussian GLM with a log link of the
#     similarity on lags of 2 kyr or more;
#   - speed_younger, speed_older: the speed after and before 6 cal ka BP
#     (exploratory, for the table only: on invented data the older part
#     looks too fast, see the folder Association_change_checks);
#   - speed_slice_quality: the speed with one term per slice for the
#     quality of its associations.
#   The 95% intervals come from leaving out ten regions of sites in turn.
#   They cover the choice of sites, not the choice of taxa.
# Workflow contract:
#   Requires the full store of stage 03 component
#   11_fit_paleo_association_site_groups.R. Reads that store only and
#   writes dated tables to Outputs/Tables/.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

source(
  here::here("R/___setup_project___.R")
)

Sys.setenv(R_CONFIG_ACTIVE = "project_paleo_association_site_groups")

config_association_change <-
  load_active_config_value("association_change")

path_store <-
  resolve_pipeline_store_path(
    pipeline_script = here::here(
      "R/Pipelines/pipeline_paleo_association_site_groups.R"
    ),
    target_store = load_active_config_value("target_store")
  )

tag_date <-
  base::format(base::Sys.Date(), "%Y-%m-%d")


#----------------------------------------------------------#
# 1. Load and check the refits -----
#----------------------------------------------------------#

data_design <-
  targets::tar_read(
    name = "data_association_site_group_design",
    store = path_store
  )

data_records <-
  targets::tar_read(
    name = "data_association_site_group_fit",
    store = path_store
  )

if (
  !base::setequal(
    dplyr::pull(data_design, "replicate_id"),
    dplyr::pull(data_records, "replicate_id")
  )
) {
  cli::cli_abort(
    c(
      "The store does not hold every refit of the design.",
      "x" = "{base::nrow(data_records)} of {base::nrow(data_design)}
      refits.",
      "i" = "Run {.file 11_fit_paleo_association_site_groups.R} with the
      argument {.val full}."
    )
  )
}

share_not_converged <-
  1 - base::mean(dplyr::pull(data_records, "flag_converged"))

if (
  share_not_converged >
    purrr::chuck(config_association_change, "max_share_not_converged")
) {
  cli::cli_abort(
    "{base::round(100 * share_not_converged, 1)}% of the refits did not
    converge, more than the limit of the configuration."
  )
}

cli::cli_inform(
  c(
    "i" = "{base::nrow(data_records)} refits,
    {base::sum(!data_records[['flag_converged']])} not converged."
  )
)


#----------------------------------------------------------#
# 2. Compute the measures of change -----
#----------------------------------------------------------#

list_measures <-
  purrr::chuck(config_association_change, "measures")

min_n_minority_main <-
  purrr::chuck(config_association_change, "min_n_minority")

# The main analysis, the check with blocks of sites, and the sensitivity to
#   the smallest number of occurrences and to the correlation used.
data_analyses <-
  dplyr::bind_rows(
    tibble::tibble(
      split_type = base::c("sites", "blocks"),
      min_n_minority = min_n_minority_main,
      method = "pearson"
    ),
    tibble::tibble(
      split_type = "sites",
      min_n_minority = purrr::chuck(
        config_association_change,
        "sensitivity",
        "min_n_minority"
      ),
      method = "pearson"
    ),
    tibble::tibble(
      split_type = "sites",
      min_n_minority = min_n_minority_main,
      method = purrr::chuck(
        config_association_change,
        "sensitivity",
        "methods"
      )
    )
  ) |>
  dplyr::mutate(
    analysis_role = dplyr::if_else(
      condition = dplyr::row_number() == 1L,
      true = "main",
      false = "sensitivity"
    ),
    list_change = purrr::pmap(
      .l = base::list(
        .data[["split_type"]],
        .data[["min_n_minority"]],
        .data[["method"]]
      ),
      .f = ~ summarise_association_change(
        data_records = dplyr::filter(
          data_records,
          .data[["split_type"]] == ..1
        ),
        lag_retained = purrr::chuck(list_measures, "lag_retained"),
        min_lag = purrr::chuck(list_measures, "min_lag"),
        age_boundary = purrr::chuck(list_measures, "age_boundary"),
        min_n_minority = ..2,
        method = ..3
      )
    )
  ) |>
  dplyr::relocate("analysis_role")

# One table per part of the result, with the settings of the analysis. The
#   settings of the measures are repeated so that the tables can be read
#   on their own.
list_tables <-
  base::c("change", "retained", "pairs", "left_out") |>
  rlang::set_names() |>
  purrr::map(
    .f = ~ {
      table_name <- .x

      data_analyses |>
        dplyr::mutate(
          data_part = .data[["list_change"]] |>
            purrr::map(
              .f = ~ purrr::chuck(.x, table_name)
            )
        ) |>
        dplyr::select(-"list_change") |>
        tidyr::unnest("data_part")
    }
  )

data_change <-
  purrr::chuck(list_tables, "change") |>
  dplyr::mutate(
    age_min = base::min(dplyr::pull(data_design, "age")),
    age_max = base::max(dplyr::pull(data_design, "age")),
    lag_retained = purrr::chuck(list_measures, "lag_retained"),
    min_lag = purrr::chuck(list_measures, "min_lag"),
    age_boundary = purrr::chuck(list_measures, "age_boundary")
  )

data_refits <-
  data_records |>
  dplyr::select(
    -dplyr::any_of(
      base::c(
        "vec_taxon_names",
        "mat_residual_correlation",
        "vec_n_minority"
      )
    )
  )


#----------------------------------------------------------#
# 3. Save the tables -----
#----------------------------------------------------------#

base::list(
  paleo_association_change = data_change,
  paleo_association_change_retained = purrr::chuck(
    list_tables,
    "retained"
  ),
  paleo_association_change_pairs = purrr::chuck(list_tables, "pairs"),
  paleo_association_change_regions_left_out = purrr::chuck(
    list_tables,
    "left_out"
  ),
  paleo_association_change_refits = data_refits
) |>
  purrr::iwalk(
    .f = ~ readr::write_csv(
      x = .x,
      file = here::here(
        "Outputs/Tables",
        stringr::str_glue("{.y}_{tag_date}.csv")
      )
    )
  )

data_change |>
  dplyr::filter(.data[["analysis_role"]] == "main") |>
  dplyr::select(
    "continent_id",
    "measure",
    "estimate",
    "lwr_95",
    "upr_95"
  ) |>
  print(n = Inf)
