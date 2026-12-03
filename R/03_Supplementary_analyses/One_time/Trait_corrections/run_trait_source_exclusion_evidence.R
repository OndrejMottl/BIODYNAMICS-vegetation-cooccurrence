#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#     Evidence for the VegVault 2.0.0 source exclusion rules
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# One-time runner of the VegVault 2.0.0 trait review. It writes the
#   evidence behind the approved exclusion rules in
#   Data/Input/Trait_corrections/VegVault_2_0_0/trait_source_scale_rules.csv
#   and behind the decision to keep the plant-height values:
#   - AlpinePlants_Austria (data source 122): leaf mass per area values
#     compared with the same taxa from other sources;
#   - datasets of every trait domain with at least 10 taxa and at most 8
#     distinct values, and the values of such leaf-area datasets, which
#     hold leaf-size classes instead of measurements;
#   - plant-height datasets with few distinct values, and how the values
#     of The Xylem/Phloem Database (data source 478) lie on a class set.
# Inputs: data_traits_raw of the VegVault 2.0.0 trait store under
#   Data/Temp (read-only).
# Outputs (Outputs/Reports/Trait_corrections/raw/):
#   - trait_source_exclusion_alpineplants_lma_ratios.csv
#   - trait_source_exclusion_class_valued_values.csv
#   - trait_class_valued_datasets_2026-12-01.csv
#   - trait_height_few_value_datasets_2026-12-02.csv
#   - trait_height_source_478_summary.csv
# The rule rows themselves are written by hand and approved by the
#   reviewer of record; this runner changes no input file.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

Sys.setenv(
  R_CONFIG_ACTIVE = "project_traits_reference",
  BIODYNAMICS_PREPROCESSING_WORKER = "false",
  BIODYNAMICS_PREPROCESSING_WORKERS = ""
)
source(here::here("R/___setup_project___.R"))

path_store_v2 <-
  here::here(
    "Data/Temp/vegvault_2_migration/traits_reference_v2",
    "pipeline_traits_reference"
  )

dir_output <-
  here::here("Outputs/Reports/Trait_corrections/raw")

# A dataset holds class values instead of measurements when it covers
#   many taxa with few distinct values
n_min_taxa_class_scan <- 10L
n_max_values_class_scan <- 8L

config_source_id_alpineplants <- 122L
config_source_id_xylem_phloem <- 478L

# Step of the grid on which plant-height class values lie (m)
config_height_grid_step_m <- 0.05

data_traits_raw <-
  targets::tar_read(
    name = "data_traits_raw",
    store = path_store_v2
  )


#----------------------------------------------------------#
# 1. AlpinePlants leaf mass per area -----
#----------------------------------------------------------#

# Ratio of the AlpinePlants median to the median of the same taxon in
#   all other sources, per taxon with records in both
data_lma <-
  data_traits_raw |>
  dplyr::filter(
    .data[["trait_domain_name"]] == "Leaf mass per area",
    !base::is.na(.data[["data_source_id"]])
  ) |>
  dplyr::mutate(
    is_alpineplants = .data[["data_source_id"]] == config_source_id_alpineplants
  )

data_alpineplants_ratios <-
  data_lma |>
  dplyr::summarise(
    median_value = stats::median(.data[["trait_value"]]),
    n_records = dplyr::n(),
    .by = c("taxon_name", "is_alpineplants")
  ) |>
  tidyr::pivot_wider(
    names_from = "is_alpineplants",
    values_from = c("median_value", "n_records")
  ) |>
  dplyr::rename(
    median_alpineplants = "median_value_TRUE",
    median_other_sources = "median_value_FALSE",
    n_alpineplants = "n_records_TRUE",
    n_other_sources = "n_records_FALSE"
  ) |>
  dplyr::filter(
    !base::is.na(.data[["median_alpineplants"]]),
    !base::is.na(.data[["median_other_sources"]])
  ) |>
  dplyr::mutate(
    ratio = .data[["median_alpineplants"]] /
      .data[["median_other_sources"]]
  ) |>
  dplyr::arrange(.data[["taxon_name"]])

readr::write_csv(
  x = data_alpineplants_ratios,
  file = base::file.path(
    dir_output,
    "trait_source_exclusion_alpineplants_lma_ratios.csv"
  )
)

data_lma |>
  dplyr::filter(.data[["is_alpineplants"]]) |>
  dplyr::summarise(
    n_records = dplyr::n(),
    n_taxa = dplyr::n_distinct(.data[["taxon_name"]]),
    n_datasets = dplyr::n_distinct(.data[["dataset_id"]]),
    rules = stringr::str_c(
      base::unique(.data[["conversion_rule_key"]]),
      collapse = ", "
    )
  ) |>
  base::print()

data_alpineplants_ratios |>
  dplyr::summarise(
    n_taxa_compared = dplyr::n(),
    ratio_lwr_80 = stats::quantile(x = .data[["ratio"]], probs = 0.10),
    ratio_lwr_50 = stats::quantile(x = .data[["ratio"]], probs = 0.25),
    ratio_median = stats::median(.data[["ratio"]]),
    ratio_upr_50 = stats::quantile(x = .data[["ratio"]], probs = 0.75),
    ratio_upr_80 = stats::quantile(x = .data[["ratio"]], probs = 0.90)
  ) |>
  base::print()


#----------------------------------------------------------#
# 2. Leaf-area datasets with class values -----
#----------------------------------------------------------#

data_class_datasets <-
  data_traits_raw |>
  dplyr::filter(.data[["trait_domain_name"]] == "Leaf Area") |>
  dplyr::summarise(
    n_records = dplyr::n(),
    n_taxa = dplyr::n_distinct(.data[["taxon_name"]]),
    n_values = dplyr::n_distinct(.data[["trait_value"]]),
    .by = c("dataset_id", "dataset_name", "data_source_id")
  ) |>
  dplyr::filter(
    .data[["n_taxa"]] >= n_min_taxa_class_scan,
    .data[["n_values"]] <= n_max_values_class_scan
  )

data_class_values <-
  data_traits_raw |>
  dplyr::filter(.data[["trait_domain_name"]] == "Leaf Area") |>
  dplyr::semi_join(
    y = data_class_datasets,
    by = dplyr::join_by("dataset_id", "dataset_name", "data_source_id")
  ) |>
  dplyr::count(
    .data[["data_source_id"]],
    .data[["dataset_id"]],
    .data[["dataset_name"]],
    .data[["conversion_rule_key"]],
    .data[["trait_value"]],
    name = "n_records"
  ) |>
  dplyr::arrange(
    .data[["data_source_id"]],
    .data[["dataset_id"]],
    .data[["trait_value"]]
  )

readr::write_csv(
  x = data_class_values,
  file = base::file.path(
    dir_output,
    "trait_source_exclusion_class_valued_values.csv"
  )
)

data_class_datasets |>
  dplyr::arrange(.data[["data_source_id"]], .data[["dataset_id"]]) |>
  base::print(n = Inf)


#----------------------------------------------------------#
# 3. Datasets with few distinct values in every domain -----
#----------------------------------------------------------#

data_few_value_datasets <-
  data_traits_raw |>
  dplyr::summarise(
    n_records = dplyr::n(),
    n_taxa = dplyr::n_distinct(.data[["taxon_name"]]),
    n_values = dplyr::n_distinct(.data[["trait_value"]]),
    .by = c(
      "dataset_id",
      "dataset_name",
      "data_source_id",
      "trait_domain_name"
    )
  ) |>
  dplyr::filter(
    .data[["n_taxa"]] >= n_min_taxa_class_scan,
    .data[["n_values"]] <= n_max_values_class_scan
  ) |>
  dplyr::arrange(
    .data[["trait_domain_name"]],
    .data[["n_values"]]
  )

readr::write_csv(
  x = data_few_value_datasets,
  file = base::file.path(
    dir_output,
    "trait_class_valued_datasets_2026-12-01.csv"
  )
)

data_few_value_datasets |>
  dplyr::count(.data[["trait_domain_name"]], name = "n_datasets") |>
  base::print()


#----------------------------------------------------------#
# 4. Plant height: few-value datasets and source 478 -----
#----------------------------------------------------------#

data_height <-
  data_traits_raw |>
  dplyr::filter(.data[["trait_domain_name"]] == "Plant heigh")

data_height_with_source <-
  data_height |>
  dplyr::filter(!base::is.na(.data[["data_source_id"]]))

data_height_sources <-
  data_height |>
  dplyr::summarise(
    n_source_records = dplyr::n(),
    n_source_datasets = dplyr::n_distinct(.data[["dataset_id"]]),
    .by = "data_source_id"
  )

# The values column lists up to 12 distinct values (4 significant
#   digits); the grid share is the share of values on a 5 cm step
data_height_few_value_datasets <-
  data_height |>
  dplyr::summarise(
    n_records = dplyr::n(),
    n_taxa = dplyr::n_distinct(.data[["taxon_name"]]),
    n_values = dplyr::n_distinct(.data[["trait_value"]]),
    values = stringr::str_c(
      utils::head(
        x = base::sort(
          base::unique(base::signif(x = .data[["trait_value"]], digits = 4L))
        ),
        n = 12L
      ),
      collapse = " "
    ),
    share_on_5cm_grid = base::mean(
      base::abs(
        .data[["trait_value"]] / config_height_grid_step_m -
          base::round(
            x = .data[["trait_value"]] / config_height_grid_step_m
          )
      ) < 1e-6
    ),
    .by = c(
      "data_source_id",
      "dataset_id",
      "dataset_name",
      "conversion_rule_key"
    )
  ) |>
  dplyr::filter(
    .data[["n_taxa"]] >= n_min_taxa_class_scan,
    .data[["n_values"]] <= n_max_values_class_scan
  ) |>
  dplyr::arrange(
    .data[["data_source_id"]],
    .data[["n_values"]],
    .data[["dataset_id"]]
  ) |>
  dplyr::left_join(
    y = data_height_sources,
    by = dplyr::join_by("data_source_id")
  )

readr::write_csv(
  x = data_height_few_value_datasets,
  file = base::file.path(
    dir_output,
    "trait_height_few_value_datasets_2026-12-02.csv"
  )
)

# Source 478: share of values on its class set, and the taxa for which
#   it is the only height source
vec_height_classes_478 <-
  base::c(0.05, 0.1, 0.2, 0.3, 0.4, 0.6, 0.8, 1, 1.5, 3, 10)

data_height_478 <-
  data_height |>
  dplyr::filter(
    .data[["data_source_id"]] == config_source_id_xylem_phloem
  ) |>
  dplyr::mutate(
    is_on_class_set =
      base::round(x = .data[["trait_value"]], digits = 6L) %in%
      vec_height_classes_478
  )

vec_taxa_478 <-
  base::unique(data_height_478[["taxon_name"]])

# Records without a source count neither as source 478 nor as another
#   source, as in the total number of taxa
vec_taxa_other_sources <-
  data_height_with_source |>
  dplyr::filter(
    .data[["data_source_id"]] != config_source_id_xylem_phloem
  ) |>
  dplyr::pull("taxon_name") |>
  base::unique()

data_height_478_datasets <-
  data_height_478 |>
  dplyr::summarise(
    share_on_class_set = base::mean(.data[["is_on_class_set"]]),
    .by = "dataset_id"
  )

data_height_478_summary <-
  tibble::tibble(
    data_source_id = config_source_id_xylem_phloem,
    class_set_m = stringr::str_c(vec_height_classes_478, collapse = " "),
    n_records = base::nrow(data_height_478),
    n_datasets = base::nrow(data_height_478_datasets),
    n_taxa = base::length(vec_taxa_478),
    share_on_class_set = base::mean(data_height_478[["is_on_class_set"]]),
    n_datasets_all_on_class_set = base::sum(
      data_height_478_datasets[["share_on_class_set"]] == 1
    ),
    n_taxa_only_source = base::sum(
      !vec_taxa_478 %in% vec_taxa_other_sources
    ),
    n_taxa_all_sources =
      dplyr::n_distinct(data_height_with_source[["taxon_name"]])
  )

readr::write_csv(
  x = data_height_478_summary,
  file = base::file.path(
    dir_output,
    "trait_height_source_478_summary.csv"
  )
)

base::print(data_height_478_summary, width = Inf)
