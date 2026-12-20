#' @title Build a Manuscript Figure Palette
#' @description
#' Returns a colourblind-aware named palette for a supported scientific
#' semantic domain. Mappings are stable across all main-analysis figures.
#' @param domain Character scalar selecting the semantic palette.
#' @return A named character vector of hexadecimal colours.
#' @export
build_manuscript_palette <- function(
    domain = base::c(
      "variance_component",
      "data_source",
      "taxonomic_resolution",
      "continent",
      "availability",
      "covariance_penalty",
      "similarity_mode"
    )) {
  domain_selected <-
    base::match.arg(domain)

  list_palettes <-
    base::list(
      variance_component = base::c(
        "Biotic co-occurrence" = "#7B3294",
        "Climate" = "#E69F00",
        "Spatial" = "#0072B2",
        "Unexplained" = "#D9D9D9"
      ),
      data_source = base::c(
        "Paleo" = "#6A3D9A",
        "Modern" = "#009E73"
      ),
      taxonomic_resolution = base::c(
        "Genus" = "#0072B2",
        "Family" = "#D55E00",
        "Functional type" = "#CC79A7"
      ),
      continent = base::c(
        "america" = "#0072B2",
        "europe" = "#009E73",
        "asia" = "#D55E00"
      ),
      availability = base::c(
        "available" = "#4D4D4D",
        "expected_infeasible" = "#F0E442",
        "missing_model" = "#BDBDBD"
      ),
      # Model pairs by whether their residual covariance was penalised
      #   (lambda_cov > 0) in neither, one, or both models
      covariance_penalty = base::c(
        "both_unpenalised" = "#332288",
        "mixed" = "#88CCEE",
        "both_penalised" = "#DDCC77"
      ),
      # Modes of comparing two association matrices: shared taxa, all taxa
      #   with absent taxa as zero, and random subsets of shared taxa
      similarity_mode = base::c(
        "shared" = "#882255",
        "union_zero" = "#44AA99",
        "rarefied" = "#999933"
      )
    )

  res_palette <-
    list_palettes[[domain_selected]]

  return(res_palette)
}
