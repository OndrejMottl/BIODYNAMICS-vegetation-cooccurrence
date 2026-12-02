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
#   Data/Input/Trait_corrections/VegVault_2_0_0/trait_source_scale_rules.csv:
#   - AlpinePlants_Austria (data source 122): leaf mass per area values
#     compared with the same taxa from other sources;
#   - leaf-area datasets that hold leaf-size class values instead of
#     measurements (at least 10 taxa and at most 8 distinct values).
# Inputs: data_traits_raw of the VegVault 2.0.0 trait store under
#   Data/Temp (read-only).
# Outputs (Outputs/Reports/Trait_corrections/raw/):
#   - trait_source_exclusion_alpineplants_lma_ratios.csv
#   - trait_source_exclusion_class_valued_values.csv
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
    is_alpineplants = .data[["data_source_id"]] == 122L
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
  data_alpineplants_ratios,
  base::file.path(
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
    ratio_q10 = stats::quantile(.data[["ratio"]], 0.10),
    ratio_q25 = stats::quantile(.data[["ratio"]], 0.25),
    ratio_median = stats::median(.data[["ratio"]]),
    ratio_q75 = stats::quantile(.data[["ratio"]], 0.75),
    ratio_q90 = stats::quantile(.data[["ratio"]], 0.90)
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
    .data[["n_taxa"]] >= 10L,
    .data[["n_values"]] <= 8L
  )

data_class_values <-
  data_traits_raw |>
  dplyr::filter(.data[["trait_domain_name"]] == "Leaf Area") |>
  dplyr::semi_join(
    data_class_datasets,
    by = c("dataset_id", "dataset_name", "data_source_id")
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
  data_class_values,
  base::file.path(
    dir_output,
    "trait_source_exclusion_class_valued_values.csv"
  )
)

data_class_datasets |>
  dplyr::arrange(.data[["data_source_id"]], .data[["dataset_id"]]) |>
  base::print(n = Inf)
