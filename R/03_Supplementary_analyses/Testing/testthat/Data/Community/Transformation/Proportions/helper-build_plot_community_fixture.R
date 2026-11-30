# Plots of two kinds: cover values (splot_1) and individual counts
#   (bien_1)
build_plot_community_fixture <- function() {
  res <-
    tibble::tibble(
      dataset_name = base::c(
        "splot_1", "splot_1", "splot_1", "bien_1", "bien_1"
      ),
      sample_name = base::c(
        "plot_cover", "plot_cover", "plot_cover", "plot_count", "plot_count"
      ),
      taxon = base::c("Fagus", "Acer", "Carex", "Quercus", "Pinus"),
      age = 0,
      value = base::c(80, 60, 10, 3, 1)
    )

  return(res)
}
