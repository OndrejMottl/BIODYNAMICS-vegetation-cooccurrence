# Association records of two continents: Europe with three slices (0 ka
#   penalised and low coverage) and America with two slices; taxon sets
#   overlap partly, so shared and union counts differ between pairs
build_association_records_fixture <- function() {
  vec_taxa_pool <-
    stringr::str_c("taxon_", base::sprintf("%02d", base::seq_len(20L)))

  data_records_layout <-
    tibble::tribble(
      ~record_id, ~continent_id, ~age, ~taxon_from, ~taxon_to, ~n_sites,
      ~lambda_cov, ~coverage_category, ~model_source,
      "eu_1000", "europe", 1000, 1L, 14L, 300L, 0, "excellent", "main",
      "eu_0", "europe", 0, 3L, 15L, 20L, 0.1, "low", "low_coverage",
      "eu_2500", "europe", 2500, 5L, 20L, 150L, 0, "good", "main",
      "am_500", "america", 500, 1L, 12L, 200L, 0, "excellent", "main",
      "am_1000", "america", 1000, 2L, 12L, 180L, 0.1, "good", "main"
    )

  res <-
    data_records_layout |>
    dplyr::mutate(
      vec_taxon_names = purrr::map2(
        .x = .data[["taxon_from"]],
        .y = .data[["taxon_to"]],
        .f = ~ vec_taxa_pool[.x:.y]
      ),
      mat_residual_correlation = purrr::map2(
        .x = .data[["vec_taxon_names"]],
        .y = base::seq_along(.data[["record_id"]]),
        .f = ~ build_association_matrix_fixture(
          vec_taxon_names = .x,
          seed = 900722L + .y
        )
      ),
      n_taxa = purrr::map_int(.data[["vec_taxon_names"]], base::length)
    ) |>
    dplyr::select(-"taxon_from", -"taxon_to")

  return(res)
}
