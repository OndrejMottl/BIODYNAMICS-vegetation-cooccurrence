# Target names that a tidyselect expression selects from a name vector
capture_selected_names <- function(names, vec_all) {
  base::names(
    tidyselect::eval_select(
      expr = names,
      data = stats::setNames(base::seq_along(vec_all), vec_all)
    )
  )
}
