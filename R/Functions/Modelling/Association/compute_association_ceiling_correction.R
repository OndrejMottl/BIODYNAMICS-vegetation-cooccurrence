#' @title Compute Ceiling-Corrected Association Similarities
#' @description
#' Divides the similarity of every slice pair by the geometric mean of the
#' reproducibility ceilings of its two slices (correction for
#' attenuation). Slices without a measured ceiling get one interpolated
#' in log(site count) from the measured slices of their group.
#' @param data_pairs
#' A data frame of slice pairs with `continent_id`, `method`, `age_1`,
#' `age_2`, `n_sites_1`, `n_sites_2` and `similarity`.
#' @param data_ceiling_slices
#' A data frame of measured ceilings with `continent_id`, `method`, `age`
#' and `ceiling`; at least one slice per `continent_id` and `method` of
#' `data_pairs`. A missing `ceiling` (a model without two converged
#' seed replicates) is left out with a warning.
#' @param verbose
#' Logical. If `TRUE` (default), warns about ceilings that are left out.
#' @return
#' `data_pairs` with the added columns `ceiling_1`, `ceiling_2`,
#' `ceiling_source_1`, `ceiling_source_2` (`"measured"`, `"interpolated"`
#' or `"held_constant"`) and `similarity_corrected`
#' (`similarity / sqrt(ceiling_1 * ceiling_2)`).
#' @details
#' The site count of each slice is taken from `data_pairs`. Within a
#' continent and method, a slice with a measured ceiling keeps it; any
#' other slice gets the linear interpolation of the measured ceilings in
#' log(site count), held at the nearest measured value outside the
#' measured range ([stats::approx()] with `rule = 2`). With one measured
#' slice, or several measured slices with one site count, every slice gets
#' their (mean) ceiling. A corrected similarity can exceed
#' 1 when the observed similarity is above the ceilings; it is kept as is.
#' Ceiling uncertainty is not propagated. A measured ceiling whose slice
#' is not in `data_pairs` (within a continent and method that is) cannot
#' be placed in log(site count); it is left out with a warning. A slice
#' whose ceiling is missing is treated as unmeasured and gets an
#' interpolated ceiling.
#' @seealso [summarise_association_ceiling()]
#' @examples
#' \dontrun{
#' compute_association_ceiling_correction(
#'   data_pairs = data_temporal_pairs,
#'   data_ceiling_slices = data_ceiling_slices
#' )
#' }
#' @export
compute_association_ceiling_correction <- function(
  data_pairs,
  data_ceiling_slices,
  verbose = TRUE
) {
  vec_pair_columns <-
    base::c(
      "continent_id",
      "method",
      "age_1",
      "age_2",
      "n_sites_1",
      "n_sites_2",
      "similarity"
    )

  assertthat::assert_that(
    base::is.data.frame(data_pairs) &&
      base::all(vec_pair_columns %in% base::names(data_pairs)),
    msg = stringr::str_c(
      "`data_pairs` must hold the columns ",
      stringr::str_c(vec_pair_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::is.data.frame(data_ceiling_slices) &&
      base::all(
        base::c("continent_id", "method", "age", "ceiling") %in%
          base::names(data_ceiling_slices)
      ),
    msg = stringr::str_c(
      "`data_ceiling_slices` must hold `continent_id`, `method`, `age` ",
      "and `ceiling`."
    )
  )

  assertthat::assert_that(
    assertthat::is.flag(verbose) && !base::is.na(verbose),
    msg = "`verbose` must be TRUE or FALSE."
  )

  data_ceilings_missing <-
    data_ceiling_slices |>
    dplyr::filter(base::is.na(.data[["ceiling"]]))

  if (
    base::nrow(data_ceilings_missing) > 0L &&
      base::isTRUE(verbose)
  ) {
    cli::cli_warn(
      c(
        "{base::nrow(data_ceilings_missing)} missing ceiling{?s} left out:
        no converged seed pair.",
        "!" = "{stringr::str_c(
          data_ceilings_missing[['continent_id']],
          data_ceilings_missing[['method']],
          data_ceilings_missing[['age']],
          sep = ' / '
        )}"
      )
    )
  }

  data_ceilings_kept <-
    data_ceiling_slices |>
    dplyr::filter(!base::is.na(.data[["ceiling"]]))

  data_slices <-
    dplyr::bind_rows(
      data_pairs |>
        dplyr::select(
          "continent_id",
          "method",
          age = "age_1",
          n_sites = "n_sites_1"
        ),
      data_pairs |>
        dplyr::select(
          "continent_id",
          "method",
          age = "age_2",
          n_sites = "n_sites_2"
        )
    ) |>
    dplyr::distinct()

  assertthat::assert_that(
    base::anyDuplicated(
      dplyr::select(data_slices, "continent_id", "method", "age")
    ) ==
      0L,
    msg = "A slice has more than one site count in `data_pairs`."
  )

  data_slices_measured <-
    data_slices |>
    dplyr::inner_join(
      data_ceilings_kept |>
        dplyr::select("continent_id", "method", "age", "ceiling"),
      by = dplyr::join_by("continent_id", "method", "age"),
      relationship = "one-to-one"
    )

  data_ceilings_unused <-
    data_ceilings_kept |>
    dplyr::semi_join(
      data_slices,
      by = dplyr::join_by("continent_id", "method")
    ) |>
    dplyr::anti_join(
      data_slices,
      by = dplyr::join_by("continent_id", "method", "age")
    )

  if (
    base::nrow(data_ceilings_unused) > 0L &&
      base::isTRUE(verbose)
  ) {
    cli::cli_warn(
      c(
        "{base::nrow(data_ceilings_unused)} measured ceiling{?s} left out:
        the slice is not in `data_pairs`.",
        "!" = "{stringr::str_c(
          data_ceilings_unused[['continent_id']],
          data_ceilings_unused[['method']],
          data_ceilings_unused[['age']],
          sep = ' / '
        )}"
      )
    )
  }

  data_groups_missing <-
    data_slices |>
    dplyr::distinct(.data[["continent_id"]], .data[["method"]]) |>
    dplyr::anti_join(
      data_slices_measured,
      by = dplyr::join_by("continent_id", "method")
    )

  if (
    base::nrow(data_groups_missing) > 0L
  ) {
    cli::cli_abort(
      c(
        "No measured ceiling for
        {base::nrow(data_groups_missing)} continent and method group{?s}.",
        "x" = "{stringr::str_c(
          data_groups_missing[['continent_id']],
          data_groups_missing[['method']],
          sep = ' / '
        )}"
      )
    )
  }

  data_slice_ceilings <-
    data_slices |>
    dplyr::left_join(
      data_slices_measured |>
        dplyr::select("continent_id", "method", "age", "ceiling"),
      by = dplyr::join_by("continent_id", "method", "age"),
      relationship = "one-to-one"
    ) |>
    dplyr::group_by(.data[["continent_id"]], .data[["method"]]) |>
    dplyr::mutate(
      log_sites = base::log(.data[["n_sites"]]),
      log_sites_min_measured = base::min(
        .data[["log_sites"]][!base::is.na(.data[["ceiling"]])]
      ),
      log_sites_max_measured = base::max(
        .data[["log_sites"]][!base::is.na(.data[["ceiling"]])]
      ),
      ceiling_resolved = dplyr::if_else(
        condition = !base::is.na(.data[["ceiling"]]),
        true = .data[["ceiling"]],
        # stats::approx() needs two distinct site counts; with one, the
        #   measured ceilings are averaged as approx(ties = mean) would
        false = if (
          dplyr::n_distinct(
            .data[["log_sites"]][!base::is.na(.data[["ceiling"]])]
          ) ==
            1L
        ) {
          base::rep(
            base::mean(
              .data[["ceiling"]][!base::is.na(.data[["ceiling"]])]
            ),
            dplyr::n()
          )
        } else {
          stats::approx(
            x = .data[["log_sites"]][!base::is.na(.data[["ceiling"]])],
            y = .data[["ceiling"]][!base::is.na(.data[["ceiling"]])],
            xout = .data[["log_sites"]],
            rule = 2,
            ties = base::mean
          )[["y"]]
        }
      ),
      ceiling_source = dplyr::case_when(
        !base::is.na(.data[["ceiling"]]) ~ "measured",
        .data[["log_sites"]] < .data[["log_sites_min_measured"]] |
          .data[["log_sites"]] > .data[["log_sites_max_measured"]] ~
          "held_constant",
        .default = "interpolated"
      )
    ) |>
    dplyr::ungroup() |>
    dplyr::select(
      "continent_id",
      "method",
      "age",
      ceiling_value = "ceiling_resolved",
      "ceiling_source"
    )

  res <-
    data_pairs |>
    dplyr::left_join(
      data_slice_ceilings |>
        dplyr::rename(
          ceiling_1 = "ceiling_value",
          ceiling_source_1 = "ceiling_source"
        ),
      by = dplyr::join_by("continent_id", "method", "age_1" == "age"),
      relationship = "many-to-one"
    ) |>
    dplyr::left_join(
      data_slice_ceilings |>
        dplyr::rename(
          ceiling_2 = "ceiling_value",
          ceiling_source_2 = "ceiling_source"
        ),
      by = dplyr::join_by("continent_id", "method", "age_2" == "age"),
      relationship = "many-to-one"
    ) |>
    dplyr::mutate(
      similarity_corrected = .data[["similarity"]] /
        base::sqrt(.data[["ceiling_1"]] * .data[["ceiling_2"]])
    )

  return(res)
}
