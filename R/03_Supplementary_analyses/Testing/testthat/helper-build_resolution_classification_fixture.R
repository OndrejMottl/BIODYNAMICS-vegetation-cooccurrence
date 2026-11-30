# Classification table holding original names only: "Fagus" is never a
#   row, "Quercus" is
build_resolution_classification_fixture <- function() {
  res <-
    tibble::tibble(
      sel_name = base::c(
        "Fagus sylvatica", "Fagus orientalis", "Quercus", "Quercus robur"
      ),
      kingdom = "Plantae",
      family = "Fagaceae",
      genus = base::c("Fagus", "Fagus", "Quercus", "Quercus")
    )

  return(res)
}
