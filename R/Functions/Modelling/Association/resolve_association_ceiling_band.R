#' @title Resolve the Band of a Reproducibility Ceiling
#' @description
#' Assigns a reproducibility ceiling (the median similarity of seed
#' replicates of the same model) to the decision band frozen before the
#' replicate refits were run.
#' @param vec_ceiling
#' Numeric vector of ceilings (median replicate similarities); `NA`
#' allowed.
#' @param threshold_sound
#' Numeric scalar. A ceiling at or above it is `"sound"`. Default `0.85`.
#' @param threshold_noise
#' Numeric scalar below `threshold_sound`. A ceiling at or below it is
#' `"noise_dominated"`. Default `0.65`.
#' @return
#' A character vector of the length of `vec_ceiling`: `"sound"`
#' (measurement sound, ceiling-corrected results are the main analysis),
#' `"usable"` (ceiling correction mandatory) or `"noise_dominated"` (the
#' decay is not supported); `NA` for a missing ceiling.
#' @details
#' The bands and their meaning were frozen before any replicate result was
#' inspected; the thresholds are read from the configuration.
#' @seealso [summarise_association_ceiling()]
#' @examples
#' resolve_association_ceiling_band(vec_ceiling = c(0.9, 0.7, 0.5))
#' @export
resolve_association_ceiling_band <- function(
  vec_ceiling,
  threshold_sound = 0.85,
  threshold_noise = 0.65
) {
  assertthat::assert_that(
    base::is.numeric(vec_ceiling),
    msg = "`vec_ceiling` must be numeric."
  )

  assertthat::assert_that(
    base::is.numeric(threshold_sound) &&
      base::length(threshold_sound) == 1L &&
      base::is.numeric(threshold_noise) &&
      base::length(threshold_noise) == 1L &&
      !base::is.na(threshold_sound) &&
      !base::is.na(threshold_noise) &&
      threshold_noise < threshold_sound,
    msg = stringr::str_c(
      "`threshold_noise` and `threshold_sound` must be single numbers ",
      "with `threshold_noise` below `threshold_sound`."
    )
  )

  res <-
    dplyr::case_when(
      base::is.na(vec_ceiling) ~ NA_character_,
      vec_ceiling >= threshold_sound ~ "sound",
      vec_ceiling <= threshold_noise ~ "noise_dominated",
      .default = "usable"
    )

  return(res)
}
