# A small nested grid (two continents, three regions with models plus one
#   without, five local units) and the taxa of each available model, built
#   so that the shared-taxon and size-ratio rules give hand-checkable
#   coverage counts
build_association_nested_coverage_fixture <- function() {
  vec_taxa_t <-
    stringr::str_c("t", base::sprintf("%02d", base::seq_len(40L)))

  vec_taxa_a <-
    stringr::str_c("a", base::sprintf("%02d", base::seq_len(28L)))

  data_grid <-
    tibble::tibble(
      scale_id = base::c(
        "europe", "america", "eu_r001", "eu_r002", "eu_r003", "am_r001",
        "eu_r001_l001", "eu_r001_l002", "eu_r002_l001", "eu_r003_l001",
        "am_r001_l001"
      ),
      parent_id = base::c(
        NA_character_, NA_character_, "europe", "europe", "europe",
        "america", "eu_r001", "eu_r001", "eu_r002", "eu_r003", "am_r001"
      )
    )

  list_taxa <-
    base::list(
      europe = vec_taxa_t[1:40],
      america = base::c(vec_taxa_t[1:12], vec_taxa_a[1:28]),
      eu_r001 = vec_taxa_t[1:20],
      eu_r002 = vec_taxa_t[5:34],
      am_r001 = base::c(vec_taxa_t[1:10], vec_taxa_a[1:10]),
      eu_r001_l001 = vec_taxa_t[1:12],
      eu_r001_l002 = vec_taxa_t[3:16],
      eu_r002_l001 = vec_taxa_t[5:14],
      eu_r003_l001 = vec_taxa_t[1:15],
      am_r001_l001 = base::c(vec_taxa_t[1:10], vec_taxa_a[1:5])
    )

  data_records <-
    tibble::tibble(
      unit_id = base::names(list_taxa),
      tier = base::c(
        "continental", "continental", "regional", "regional", "regional",
        "local", "local", "local", "local", "local"
      ),
      continent_id = base::c(
        "europe", "america", "europe", "europe", "america",
        "europe", "europe", "europe", "europe", "america"
      ),
      vec_taxon_names = base::unname(list_taxa),
      n_taxa = base::unname(purrr::map_int(list_taxa, base::length))
    )

  res <-
    base::list(
      data_records = data_records,
      data_grid = data_grid
    )

  return(res)
}
