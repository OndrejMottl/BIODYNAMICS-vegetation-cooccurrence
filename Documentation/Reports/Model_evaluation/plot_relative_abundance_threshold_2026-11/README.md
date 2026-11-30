# Minimum relative abundance of a taxon in a vegetation plot: evidence (November 2026)

Evidence for the configuration key `data_processing.minimal_relative_abundance_plots` ([#205]), the minimum relative abundance of a taxon in a vegetation plot (its value divided by the plot total). Records below it are removed before the modern community models are fitted, in the same way as `minimal_proportion_of_pollen` (0.01) removes rare pollen types from fossil samples. The value is set to 0.0025.

The data are the continental windows of `Data/Input/spatial_grid.csv` on VegVault 2.0.0, at genus and family resolution, with the per-resolution classification from the plants' original taxon names ([#218]). No production store was used.

## Files

| File | Content |
| --- | --- |
| `plot_threshold_filter_effects.csv` | Per continent, resolution and candidate threshold (0, 0.001, 0.0025, 0.005, 0.01): the plot records and plots before filtering, the records removed and the plots changed or emptied by the threshold, the taxa before and after the core and sample filters, and the size of the resulting plot-by-taxon matrix. Threshold 0 is the reference: it removes nothing. |
| `plot_relative_abundance_summary.csv` | Per continent at genus resolution: the plots, the median number of genera per plot, the share of each plot's total that remains after the Plantae filter and the classification, and lower quantiles of relative abundance. |

Both files are written by `R/03_Supplementary_analyses/Diagnostics/Data_processing/Community/Plot_threshold/diagnose_plot_relative_abundance_threshold.R`; its README describes the inputs and how to rerun it.

## Effect of the candidate thresholds

At 0.0025, the threshold removes 0.8 % of the genus-level plot records in Europe and 1.1 % in Asia, and 19.8 % in America. At most 2 (Europe), 4 (Asia) and 46 (America) genera leave the model matrix through the core and sample filters, and no plot leaves it in Europe or Asia (2 in America). Family resolution responds in the same pattern with smaller losses.

Above 0.0025 the losses rise steeply: at 0.005 Asia loses 18.6 % of its genus records and 26 genera, and at 0.01 every continent loses between a quarter and a half of its genus records (`pct_records_removed`).

The threshold changes the records within plots far more than the matrix size: Europe keeps between 834 and 883 genera at every candidate, so the threshold does not shorten the fitting of the modern genus models.

## Distribution of plot values

America reacts most because its plot values are much finer: 10 % of its genus records lie below a relative abundance of 0.00028, against 0.0055 in Europe and 0.0035 in Asia (`relative_abundance_lwr_90` in `plot_relative_abundance_summary.csv`). The source of these small values (for example plots recorded as individual counts) was not examined.

## Not covered

- The functional-type resolution is not included, because its classification depends on the threshold through the selection of the number of groups; the modern functional-type classifications are rebuilt with the chosen value.
- The matrix counts follow the community filter chain only; the later alignment with climate samples is not applied.

[#205]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/205
[#218]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/218
