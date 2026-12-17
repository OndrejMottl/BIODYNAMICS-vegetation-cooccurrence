# Fossil temporal results: record of the December 2026 build

This note records decisions about the fossil temporal results of 2026-12-17 that are not visible in the result files themselves. The results come from the refit of the temporal models with the calibrated cross-validated workflow on VegVault 2.0.0 ([#207]). For slices with too few taxa for the main model, they include low-coverage models, which are reduced models fitted with a relaxed taxon rule ([#231]).

## Files

| File | Content |
| --- | --- |
| `Outputs/Tables/paleo_temporal_patterns_unit_2026-12-17.csv` | Variance partitions and network metrics per continent and time slice. |
| `Outputs/Tables/paleo_temporal_density_2026-12-17.csv` | Samples, locations and model status per slice. |
| `Outputs/Tables/paleo_temporal_coverage_2026-12-17.csv` | Data-coverage category per slice (excellent, good, low, not possible). |
| `Outputs/Figures/Temporal_continents/paleo_temporal_trajectories_predictor_inclusive_2026-12-17.png` (and `.pdf`) | Trajectories of the predictor-inclusive variance partition and of network modularity. |

The tables are written by `R/02_Main_analyses/04_Synthesis/_components/04_analyse_paleo_temporal_patterns.R` and the figure by `R/02_Main_analyses/05_Visualisation/_components/07_plot_paleo_temporal_trajectories.R`. Both only read the model stores.

## These files replace the October 2026 temporal products

The 2026-12-17 tables and figure replace the temporal products dated 2026-10-22 (`paleo_temporal_*_2026-10-22.csv` and the trajectory figure of that date). The October files came from the June 2026 fits, which used no regularisation penalties and an older VegVault version. They stay in `Outputs/` as a record and should not be used for the manuscript.

## Convergence: America 19,000 ka counts as converged

A fit counts as converged when the slope of its loss trend is below 0.01 and the median difference is below 1. `diagnose_jsdm_convergence()` rounds both values to two decimals before the rule is applied.

All temporal fits pass, except the America 19,000 ka low-coverage fit:

- its rounded slope is 0.01, so it fails the rule as applied;
- its unrounded slope is 0.0059 and its median difference 0.035, after early stopping at 322 epochs.

On 2026-12-17 Ondřej Mottl decided to count this fit as converged, because the unrounded slope is well below the threshold. `R/03_Supplementary_analyses/Diagnostics/Pipelines/Temporal/Paleo/diagnose_temporal_continents.R` applies the rule to the rounded value, so it will keep listing this slice as not converged.

## Network metrics in slices without a model

Network metrics (connectance, modularity Q, nestedness) are computed from the community data of each slice, not from a fitted model. They therefore exist for the Northern Asia slices at 500, 1000 and 6000 ka, which have too few taxa for any model. In the unit table these rows have `availability_status = "data_only"`. The trajectory figure leaves them out, so that every plotted slice has a model.

## Caveat: biotic share and regularisation

The biotic co-occurrence share is about 15–20% in the slices older than 12 ka in Europe and North America, and about 50–60% from 12 ka to 0.5 ka. It is low again at 0 ka. The change coincides with a switch of the selected regularisation candidate between `candidate_008` and `candidate_004`. The two candidates differ only in the penalty on the species covariance matrix (`lambda_cov` 0.1 against 0), which is the term that carries the biotic associations.

All Northern Asia slices use the penalised `candidate_008`, borrowed from North America, so Asia's low biotic share depends on the same choice. Until the sensitivity check proposed in [#238] is decided, the temporal change in the biotic share must not be read as ecological without this caveat.

[#207]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/207
[#231]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/pull/231
[#238]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/238
