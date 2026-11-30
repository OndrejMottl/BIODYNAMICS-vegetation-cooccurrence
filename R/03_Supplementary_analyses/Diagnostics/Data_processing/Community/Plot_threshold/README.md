# Relative-abundance threshold for vegetation plots

## Purpose and backstory

The community filter chain drops records of a taxon whose value lies below a minimum proportion. For fossil pollen the value is the proportion of the pollen sum and the threshold is `data_processing.minimal_proportion_of_pollen`. Vegetation plots record cover (sPlotOpen) or counts (BIEN), so the modern pipelines first convert each plot to relative abundance, the value divided by the plot total (`prepare_plot_relative_abundance()`), and filter with their own threshold, `data_processing.minimal_relative_abundance_plots`. Its value is a decision: a low-cover species in a plot was observed in place, whereas a rare pollen type may come from far away. This diagnostic shows what candidate thresholds would remove, so that the value can be chosen before the modern models are refitted.

## Status and entry point

Status: active diagnostic.

Supported entry point: `diagnose_plot_relative_abundance_threshold.R`.

Run from the repository root with the pinned R version:

```powershell
rig run -r 4.5.1 R/03_Supplementary_analyses/Diagnostics/Data_processing/Community/Plot_threshold/diagnose_plot_relative_abundance_threshold.R
```

Add the argument `no_build` to reuse the temporary stores without rebuilding them.

## Prerequisites and configuration

- `Data/Input/VegVault.sqlite`, read by the modern pipeline through its extraction targets.
- The profile `project_modern_spatial_continental`, which sets the dataset types, the abiotic variables and the minimum core and sample counts, and the continental rows of `Data/Input/spatial_grid.csv`.
- The script builds `data_community_plantae`, `data_community_classified` and `data_combined_classification_table` of `R/Pipelines/pipeline_modern_spatial_resolution.R` for each continent in temporary stores under `Data/Temp/plot_threshold/stores/<continent>/pipeline_modern_spatial_resolution`. The store path names the continent, from which the pipeline takes its spatial unit. No production store is touched.
- Genus and family are resolved with the pipeline's own per-resolution step, `resolve_modern_community_resolution()`, which classifies the Plantae records with their original names.

## Outputs and interpretation

Outputs go to `Documentation/Reports/Model_evaluation/plot_relative_abundance_threshold_2026-11/`; its README interprets them.

- `plot_threshold_filter_effects.csv`: for each continent, resolution (genus, family) and threshold (0, 0.001, 0.0025, 0.005, 0.01), the records and plots that the minimum-proportion filter removes or changes, the taxa left after the minimum core and sample counts, and the plots and taxa of the resulting matrix. Threshold 0 removes nothing and is the reference for the columns of taxa and plots lost.
- `plot_relative_abundance_summary.csv`: per continent at genus resolution, the plots, the median number of genera per plot, the median share of a plot's total that remains after the Plantae filter and the classification, and lower quantiles of relative abundance.

The functional-type resolution is not included, because its classification depends on the threshold through the group-count selection. The matrix counts follow the community filter chain only; the later alignment with climate samples is not applied.

## Regeneration and retirement

Rerun when the database, the modern extraction settings or the filter chain change. Retire once the threshold is set and the modern models are refitted with it.
