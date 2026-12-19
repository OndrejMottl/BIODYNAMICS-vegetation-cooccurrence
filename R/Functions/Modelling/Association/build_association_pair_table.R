#' @title Build the Table of Model Pairs for Association Similarity
#' @description
#' Pairs every two association records within the same group (for example
#' every two time slices of one continent) and describes each pair: its
#' separation, the shared and union taxa, the site counts, the covariance
#' penalty and the data coverage of both models.
#' @param data_records
#' A data frame with one row per fitted model and the columns
#' `record_id` (unique), `vec_taxon_names` (list of character vectors),
#' `n_sites`, `lambda_cov`, `coverage_category`, `model_source`, every
#' column in `vec_group_columns`, and `separation_column`.
#' @param vec_group_columns
#' Character vector of column names. Pairs are formed only between records
#' with the same values in these columns.
#' @param separation_column
#' Character scalar naming a numeric column. The separation of a pair is
#' the absolute difference of its values (for example age in years).
#' @param min_shared_taxa
#' Positive integer. Pairs sharing fewer taxa get
#' `flag_comparable = FALSE`.
#' @return
#' A tibble with one row per pair, in the order of the groups and then of
#' the separation column, with the columns:
#' * `pair_index` (integer, numbered from 1 within each group, so it
#'   depends only on the records of that group) and `pair_id`
#'   (`"<record_id_1>__<record_id_2>"`);
#' * the group columns;
#' * `record_id_1`, `record_id_2` and the separation column with the
#'   suffixes `_1` and `_2`, the first record having the smaller value;
#' * `separation`;
#' * `n_taxa_1`, `n_taxa_2`, `n_taxa_min`, `n_shared_taxa`,
#'   `n_union_taxa` and `turnover_share` (`1 - n_shared / n_union`);
#' * `n_sites_1`, `n_sites_2`, `n_sites_min`;
#' * `lambda_cov_1`, `lambda_cov_2` and `covariance_penalty_class`
#'   (`"both_unpenalised"`, `"mixed"` or `"both_penalised"`; a model is
#'   penalised when `lambda_cov > 0`; `NA` when a `lambda_cov` is
#'   missing);
#' * `coverage_category_1`, `coverage_category_2`, `model_source_1`,
#'   `model_source_2` and `flag_low_coverage_in_pair` (at least one model
#'   with coverage category `"low"`);
#' * `flag_comparable`.
#' @details
#' Taxa are compared by name, so a pollen type kept above genus level
#' (for example Betulaceae) is a different taxon from a genus of the same
#' family. Records with equal values of the separation column are ordered
#' by `record_id`.
#' @seealso [compute_association_pair_similarity()]
#' @examples
#' \dontrun{
#' build_association_pair_table(
#'   data_records = data_temporal_records,
#'   vec_group_columns = "continent_id",
#'   separation_column = "age"
#' )
#' }
#' @export
build_association_pair_table <- function(
  data_records,
  vec_group_columns = "continent_id",
  separation_column = "age",
  min_shared_taxa = 10L
) {
  assertthat::assert_that(
    base::is.data.frame(data_records),
    msg = "`data_records` must be a data frame."
  )

  assertthat::assert_that(
    base::is.character(vec_group_columns),
    base::is.character(separation_column),
    base::length(separation_column) == 1L,
    msg = stringr::str_c(
      "`vec_group_columns` must be a character vector and ",
      "`separation_column` one column name."
    )
  )

  vec_required_columns <-
    base::c(
      "record_id",
      "vec_taxon_names",
      "n_sites",
      "lambda_cov",
      "coverage_category",
      "model_source",
      vec_group_columns,
      separation_column
    )

  vec_missing_columns <-
    base::setdiff(vec_required_columns, base::colnames(data_records))

  assertthat::assert_that(
    base::length(vec_missing_columns) == 0L,
    msg = stringr::str_glue(
      "`data_records` lacks the columns: ",
      "{stringr::str_c(vec_missing_columns, collapse = ', ')}."
    )
  )

  assertthat::assert_that(
    base::anyDuplicated(dplyr::pull(data_records, "record_id")) == 0L,
    msg = "`record_id` must be unique in `data_records`."
  )

  assertthat::assert_that(
    base::is.numeric(dplyr::pull(data_records, separation_column)),
    msg = stringr::str_glue(
      "The separation column '{separation_column}' must be numeric."
    )
  )

  assertthat::assert_that(
    base::is.list(dplyr::pull(data_records, "vec_taxon_names")),
    msg = "`vec_taxon_names` must be a list column of taxon names."
  )

  assertthat::assert_that(
    base::is.numeric(min_shared_taxa) &&
      base::length(min_shared_taxa) == 1L &&
      !base::is.na(min_shared_taxa) &&
      min_shared_taxa >= 1,
    msg = "`min_shared_taxa` must be one positive number."
  )

  vec_unit_columns <-
    base::c(
      "record_id",
      separation_column,
      "vec_taxon_names",
      "n_sites",
      "lambda_cov",
      "coverage_category",
      "model_source"
    )

  # A stable order of the records gives every pair a stable index, so that
  #   per-pair seeds do not depend on which pairs are later computed.
  data_units <-
    data_records |>
    dplyr::select(
      dplyr::all_of(base::c(vec_group_columns, vec_unit_columns))
    ) |>
    dplyr::arrange(
      dplyr::across(dplyr::all_of(vec_group_columns)),
      .data[[separation_column]],
      .data[["record_id"]]
    ) |>
    dplyr::mutate(unit_order = dplyr::row_number())

  data_pairs_joined <-
    data_units |>
    dplyr::inner_join(
      data_units,
      by = dplyr::join_by(
        !!!rlang::syms(vec_group_columns),
        unit_order < unit_order
      ),
      suffix = base::c("_1", "_2"),
      relationship = "many-to-many"
    ) |>
    dplyr::arrange(.data[["unit_order_1"]], .data[["unit_order_2"]])

  res <-
    data_pairs_joined |>
    dplyr::mutate(
      pair_index = dplyr::row_number(),
      .by = dplyr::all_of(vec_group_columns)
    ) |>
    dplyr::mutate(
      pair_id = stringr::str_c(
        .data[["record_id_1"]],
        "__",
        .data[["record_id_2"]]
      ),
      separation = base::abs(
        .data[[stringr::str_c(separation_column, "_2")]] -
          .data[[stringr::str_c(separation_column, "_1")]]
      ),
      n_taxa_1 = purrr::map_int(.data[["vec_taxon_names_1"]], base::length),
      n_taxa_2 = purrr::map_int(.data[["vec_taxon_names_2"]], base::length),
      n_taxa_min = base::pmin(.data[["n_taxa_1"]], .data[["n_taxa_2"]]),
      n_shared_taxa = purrr::map2_int(
        .x = .data[["vec_taxon_names_1"]],
        .y = .data[["vec_taxon_names_2"]],
        .f = ~ base::length(base::intersect(.x, .y))
      ),
      n_union_taxa = purrr::map2_int(
        .x = .data[["vec_taxon_names_1"]],
        .y = .data[["vec_taxon_names_2"]],
        .f = ~ base::length(base::union(.x, .y))
      ),
      turnover_share = 1 - .data[["n_shared_taxa"]] / .data[["n_union_taxa"]],
      n_sites_min = base::pmin(.data[["n_sites_1"]], .data[["n_sites_2"]]),
      covariance_penalty_class = dplyr::case_when(
        base::is.na(.data[["lambda_cov_1"]]) |
          base::is.na(.data[["lambda_cov_2"]]) ~
          NA_character_,
        .data[["lambda_cov_1"]] > 0 & .data[["lambda_cov_2"]] > 0 ~
          "both_penalised",
        .data[["lambda_cov_1"]] > 0 | .data[["lambda_cov_2"]] > 0 ~
          "mixed",
        .default = "both_unpenalised"
      ),
      flag_low_coverage_in_pair = .data[["coverage_category_1"]] %in% "low" |
        .data[["coverage_category_2"]] %in% "low",
      flag_comparable = .data[["n_shared_taxa"]] >= min_shared_taxa
    ) |>
    dplyr::select(
      "pair_index",
      "pair_id",
      dplyr::all_of(vec_group_columns),
      "record_id_1",
      "record_id_2",
      dplyr::all_of(
        stringr::str_c(separation_column, base::c("_1", "_2"))
      ),
      "separation",
      "n_taxa_1",
      "n_taxa_2",
      "n_taxa_min",
      "n_shared_taxa",
      "n_union_taxa",
      "turnover_share",
      "n_sites_1",
      "n_sites_2",
      "n_sites_min",
      "lambda_cov_1",
      "lambda_cov_2",
      "covariance_penalty_class",
      "coverage_category_1",
      "coverage_category_2",
      "model_source_1",
      "model_source_2",
      "flag_low_coverage_in_pair",
      "flag_comparable"
    )

  return(res)
}
