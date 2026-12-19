#' @title Bootstrap an Association Pair Analysis over Models
#' @description
#' Resamples the models (not the pairs) of a pair table with replacement,
#' rebuilds the pairs among the resampled models, and applies a fit
#' function to each resampled pair table.
#' @param data_pairs
#' A pair table of one group (for example one continent and one
#' similarity mode) with the columns `record_id_1` and `record_id_2`.
#' @param fit_function
#' A function, or a one-sided formula in the `purrr` style (`~ .x`), that
#' takes a pair table as its first argument and returns a data frame.
#' @param n_bootstrap
#' Positive integer. The number of bootstrap draws.
#' @param seed
#' Integer seed. The global random-number state is left unchanged.
#' @param verbose
#' Logical. If `TRUE` (default), progress messages are printed to
#' the console via `cli`.
#' @param ...
#' Further arguments passed to `fit_function`.
#' @return
#' A tibble binding the results of `fit_function` over the draws, with a
#' leading integer column `draw_index`.
#' @details
#' Each draw samples as many models as the table holds, with
#' replacement. A pair enters the resampled table once for every
#' combination of the draws of its two models (a model drawn twice brings
#' its pairs twice); pairs of a model with itself are never formed. This
#' keeps the dependence between pairs that share a model, which a
#' bootstrap over pairs would ignore. The draws are made first, from
#' `seed`; the fits run with [furrr::future_imap()], in parallel under a
#' parallel [future::plan()] set by the caller, with the same result.
#' @seealso [fit_association_decay()], [fit_association_covariate_model()]
#' @examples
#' \dontrun{
#' compute_association_bootstrap(
#'   data_pairs = data_pairs_europe,
#'   fit_function = ~ fit_association_decay(
#'     data_pairs = .x,
#'     min_separation = 2000
#'   ),
#'   n_bootstrap = 999L
#' )
#' }
#' @export
compute_association_bootstrap <- function(
  data_pairs,
  fit_function,
  n_bootstrap = 999L,
  seed = 1234L,
  verbose = TRUE,
  ...
) {
  assertthat::assert_that(
    base::is.data.frame(data_pairs),
    msg = "`data_pairs` must be a data frame."
  )

  vec_missing_columns <-
    base::setdiff(
      base::c("record_id_1", "record_id_2"),
      base::colnames(data_pairs)
    )

  assertthat::assert_that(
    base::length(vec_missing_columns) == 0L,
    msg = stringr::str_glue(
      "`data_pairs` lacks the columns: ",
      "{stringr::str_c(vec_missing_columns, collapse = ', ')}."
    )
  )

  assertthat::assert_that(
    base::is.numeric(n_bootstrap) &&
      base::length(n_bootstrap) == 1L &&
      !base::is.na(n_bootstrap) &&
      n_bootstrap == base::round(n_bootstrap) &&
      n_bootstrap >= 1,
    msg = "`n_bootstrap` must be one positive whole number."
  )

  assertthat::assert_that(
    base::is.numeric(seed) && base::length(seed) == 1L && !base::is.na(seed),
    msg = "`seed` must be one number."
  )

  function_fit <-
    rlang::as_function(fit_function)

  # Captured here, because `...` inside the lambda below would refer to the
  #   lambda's own arguments
  list_fit_arguments <-
    rlang::list2(...)

  vec_record_ids <-
    base::c(
      dplyr::pull(data_pairs, "record_id_1"),
      dplyr::pull(data_pairs, "record_id_2")
    ) |>
    base::unique() |>
    base::sort(method = "radix")

  n_records <-
    base::length(vec_record_ids)

  if (
    isTRUE(verbose)
  ) {
    cli::cli_inform(
      c(
        "i" = "Bootstrapping {n_bootstrap} draws over {n_records} models
        ({base::nrow(data_pairs)} pairs)."
      )
    )
  }

  list_draws <-
    withr::with_seed(
      seed = seed,
      code = base::seq_len(n_bootstrap) |>
        purrr::map(
          .f = ~ base::sample(
            x = vec_record_ids,
            size = n_records,
            replace = TRUE
          )
        )
    )

  # A pair enters a draw once per combination of the draws of its two
  #   models, which keeps pairs that share a model dependent.
  res <-
    list_draws |>
    furrr::future_imap(
      .f = ~ {
        data_draw_counts <-
          tibble::tibble(record_id = .x) |>
          dplyr::count(.data[["record_id"]], name = "n_draws")

        data_pairs_draw <-
          data_pairs |>
          dplyr::inner_join(
            dplyr::rename(
              data_draw_counts,
              record_id_1 = "record_id",
              n_draws_1 = "n_draws"
            ),
            by = dplyr::join_by(record_id_1)
          ) |>
          dplyr::inner_join(
            dplyr::rename(
              data_draw_counts,
              record_id_2 = "record_id",
              n_draws_2 = "n_draws"
            ),
            by = dplyr::join_by(record_id_2)
          ) |>
          dplyr::mutate(
            n_copies = .data[["n_draws_1"]] * .data[["n_draws_2"]]
          ) |>
          tidyr::uncount(weights = .data[["n_copies"]]) |>
          dplyr::select(-"n_draws_1", -"n_draws_2")

        rlang::exec(function_fit, data_pairs_draw, !!!list_fit_arguments) |>
          tibble::as_tibble() |>
          dplyr::mutate(draw_index = .y, .before = 1L)
      },
      .options = furrr::furrr_options(seed = NULL)
    ) |>
    purrr::list_rbind()

  return(res)
}
