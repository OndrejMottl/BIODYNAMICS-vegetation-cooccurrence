# Genus-level community of three datasets: Fagus and Quercus map to
#   functional type 1, Pinus to type 2 and Carex to type 3. Carex occurs
#   only at a proportion of 0.002, so a minimum proportion above that
#   removes functional type 3
build_ft_reference_community_fixture <- function() {
  res <-
    tidyr::expand_grid(
      dataset_name = base::c("site_1", "site_2", "site_3"),
      taxon = base::c("Fagus", "Quercus", "Pinus", "Carex")
    ) |>
    dplyr::mutate(
      sample_name = .data[["dataset_name"]],
      age = 0,
      value = dplyr::case_when(
        .data[["taxon"]] == "Carex" ~ 0.002,
        .data[["taxon"]] == "Pinus" ~ 0.298,
        .default = 0.35
      )
    )

  return(res)
}
