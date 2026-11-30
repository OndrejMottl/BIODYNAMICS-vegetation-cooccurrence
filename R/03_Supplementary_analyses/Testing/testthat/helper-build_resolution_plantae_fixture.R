# Plantae records with original names; "Fagus" occurs only through
#   species names
build_resolution_plantae_fixture <- function() {
  res <-
    tibble::tibble(
      dataset_name = base::c("site_1", "site_1", "site_1", "site_2"),
      sample_name = base::c("site_1", "site_1", "site_1", "site_2"),
      taxon = base::c(
        "Fagus sylvatica", "Fagus orientalis", "Quercus", "Quercus robur"
      ),
      age = 0,
      value = base::c(0.4, 0.1, 0.5, 1)
    )

  return(res)
}
