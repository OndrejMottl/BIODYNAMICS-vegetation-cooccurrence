# Fossil temporal results: record of the December 2026 build

This note records decisions about the fossil temporal results of 2026-12-17 that are not visible in the result files themselves. The results come from the refit of the temporal models with the calibrated cross-validated workflow on VegVault 2.0.0 ([#207]). For slices with too few taxa for the main model, they include low-coverage models, which are reduced models fitted with a relaxed taxon rule ([#231]).

## Files

| File | Content |
| --- | --- |
| `Outputs/Tables/paleo_temporal_patterns_unit_2026-12-17.csv` | Variance partitions and network metrics per continent and time slice. |
| `Outputs/Tables/paleo_temporal_density_2026-12-17.csv` | Samples, locations and model status per slice. |
| `Outputs/Tables/paleo_temporal_coverage_2026-12-17.csv` | Data-coverage category per slice (excellent, good, low, not possible). |
| `Outputs/Tables/Visualisation/paleo_temporal_trajectories_predictor_inclusive_components_2026-12-17.csv` | The variance components as plotted in the trajectory figure. |
| `Outputs/Figures/Temporal_continents/paleo_temporal_trajectories_predictor_inclusive_2026-12-17.png` (and `.pdf`) | Trajectories of the predictor-inclusive variance partition and of network modularity. |

The tables in `Outputs/Tables/` are written by `R/02_Main_analyses/04_Synthesis/_components/04_analyse_paleo_temporal_patterns.R`, which only reads the model stores. The figure and its plot tables are written by `R/02_Main_analyses/05_Visualisation/_components/07_plot_paleo_temporal_trajectories.R`, which reads the latest dated tables in `Outputs/Tables/`. The unit and density tables record the selected regularisation candidate of each slice in the column `candidate_id`.

## Tables of 2026-12-25 replace the tables above

On 2026-12-25 the unit, density and coverage tables were rebuilt as `Outputs/Tables/paleo_temporal_{patterns_unit,density,coverage}_2026-12-25.csv`. In them, the 43 slices with a covariance penalty take their variance partition from a ridge refit (same penalty strength, `alpha_cov` 1 instead of 0.5; [#252]), and the column `penalty_form` of the unit table says which model a slice uses. The shares given under "Caveat: biotic share and regularisation" below describe the half-lasso fits of 2026-12-17. `Outputs/Tables/paleo_temporal_share_by_penalty_2026-12-25.csv` gives the shares of every slice with ridge, without a covariance penalty and with the half-lasso. With ridge, the biotic share is 23–30% in Europe from 16 to 12.5 ka (37% at 0 ka), 25–38% in North America from 19.5 to 12.5 ka (36% at 0 ka) and 18–21% in Northern Asia. The step near 12 ka is smaller but remains, and it disappears when no slice has a covariance penalty, so the caveat still holds. The trajectory figure and its plot tables still show the fits of 2026-12-17.

## These files replace the October 2026 temporal products

The 2026-12-17 tables and figure replace the temporal products dated 2026-10-22 (`paleo_temporal_*_2026-10-22.csv` and the trajectory figure of that date). The October files came from the June 2026 fits, which used no regularisation penalties and an older VegVault version. They stay in `Outputs/` as a record and should not be used for the manuscript.

## Convergence: America 19,000 ka counts as converged

A fit counts as converged when the slope of its loss trend is below 0.01 and the median difference is below 1. `diagnose_jsdm_convergence()` rounds both values to two decimals before the rule is applied, so the effective threshold is an unrounded slope below 0.005.

All temporal fits pass, except the America 19,000 ka low-coverage fit:

- its rounded slope is 0.01, so it fails the rule as applied;
- its unrounded slope is 0.0059 and its median difference 0.035, after early stopping at 322 epochs.

The rounded values are stored in `list_convergence_diagnostics` of the target `list_low_coverage_jsdm_evaluation_fitted_timeslice_19000` in `Data/targets/paleo_temporal_america/pipeline_paleo_temporal`; the unrounded values were recomputed from the loss history of the same fit, with the logic of `diagnose_jsdm_convergence()` but without rounding.

On 2026-12-17 Ondřej Mottl decided to count this fit as converged, because the unrounded slope is below the stated threshold of 0.01, although above the effective threshold of 0.005. `R/03_Supplementary_analyses/Diagnostics/Pipelines/Temporal/Paleo/diagnose_temporal_continents.R` applies the rule to the rounded value, so it will keep listing this slice as not converged.

## Network metrics in slices without a model

Network metrics (connectance, modularity Q, nestedness) are computed from the community data of each slice, not from a fitted model. They therefore exist for the Northern Asia slices at 500, 1000 and 6000 ka, which have too few taxa for any model. In the unit table these rows have `availability_status = "data_only"`. The trajectory figure leaves them out, so that every plotted slice has a model.

## Caveat: biotic share and regularisation

The biotic co-occurrence share (series `Associations` in the unit table, and in the components table above) changes with the selected regularisation candidate:

- North America: 19–22% from 19.5 to 12.5 ka and 50–62% from 12 to 0.5 ka; 30% at 0 ka.
- Europe: 13–19% from 16 to 12.5 ka and 49–60% from 12 to 0.5 ka; 22% at 0 ka. The low-coverage slices at 16.5–17.5 ka, which use the tier-pooled `candidate_004`, show 56–59%.

The slices with a low share use `candidate_008`; those with a high share use `candidate_004` (column `candidate_id`). The two candidates differ only in the penalty on the species covariance matrix, which is the term that carries the biotic associations: `lambda_cov` is 0.1 for `candidate_008` and 0 for `candidate_004` (target `data_sjsdm_regularization_candidates_timeslice_*` in each temporal store).

All Northern Asia slices use the penalised `candidate_008`, borrowed from North America, so Asia's low biotic share (14–19%) depends on the same choice. Until the sensitivity check proposed in [#238] is decided, the temporal change in the biotic share must not be read as ecological without this caveat.

<!-- Issue and pull-request links -->

[#207]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/207
[#231]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/pull/231
[#238]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/238
[#252]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/252
