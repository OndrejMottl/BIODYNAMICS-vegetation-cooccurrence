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

On 2026-12-25 the unit, density and coverage tables were rebuilt as `Outputs/Tables/paleo_temporal_{patterns_unit,density,coverage}_2026-12-25.csv`. In them, the 43 slices with a covariance penalty take their variance partition from a ridge refit (same penalty strength, `alpha_cov` 1 instead of 0.5; [#252]), and the column `penalty_form` of the unit table says which model a slice uses. The shares given under "Caveat: biotic share and regularisation" below describe the half-lasso fits of 2026-12-17. `Outputs/Tables/paleo_temporal_share_by_penalty_2026-12-25.csv` gives the shares of every slice with ridge, without a covariance penalty and with the half-lasso. With ridge, the biotic share is 23–30% in Europe from 16 to 12.5 ka (37% at 0 ka), 25–38% in North America from 19.5 to 12.5 ka (36% at 0 ka) and 18–21% in Northern Asia. The step near 12 ka is smaller but remains, and it disappears when no slice has a covariance penalty, so the caveat still holds. The trajectory figure of 2026-12-26 (`Outputs/Figures/Temporal_continents/paleo_temporal_trajectories_predictor_inclusive_2026-12-26.png`) shows these shares: the ridge slices are shaded and the lines are broken where the penalty form changes.

## Association decay of 2026-12-26 replaces the decay of 2026-12-19

The decay of the similarity of residual association matrices with the lag between time slices was rebuilt on 2026-12-26 from the association records of 2026-12-25 (`Outputs/Tables/paleo_temporal_association_*_2026-12-26.csv`), and its correction for the reproducibility ceiling was extended to all fitted slices (`Outputs/Tables/paleo_association_ceiling_corrected_*_2026-12-26.csv`). These tables replace those of 2026-12-19 to 2026-12-21, in which the 25 slices with a covariance penalty had nearly empty matrices.

- **Main result:** all fitted slices, ceiling-corrected (`slice_set` = `all_fitted`, `similarity_scale` = `ceiling_corrected`).
- **Sensitivity analysis:** the slices without a covariance penalty (`unpenalised`). Their values are identical to those of 2026-12-19 and 2026-12-21.

Half-life in years with its 95% bootstrap interval, `union_zero` similarity:

| Slices | Europe | North America |
| --- | --- | --- |
| All fitted, ceiling-corrected (main) | 3791 (2556–7034) | 10,481 (5196–77,610), not identifiable |
| All fitted, uncorrected | 3835 (2586–7187) | 10,736 (5166–81,329), not identifiable |
| Without a covariance penalty, ceiling-corrected | 5544 (3132–13,669) | 26,583 (2428–338,517), not identifiable |
| All fitted with the half-lasso fits (2026-12-19), uncorrected; replaced | 5293 (3213–33,769) | 9083 (3584–131,583), not identifiable |

Four limits apply to the main result. The differences between pairs in the first two are on the ceiling-corrected scale and hold at the same lag, number of sites, number of shared taxa and data coverage (`Outputs/Tables/paleo_association_penalty_form_covariates_2026-12-26.csv`; 95% bootstrap interval in brackets).

- **Penalty form and age are tied.** The ridge slices are those from 12.5 cal ka BP on (to 16 cal ka BP in Europe and 19.5 cal ka BP in North America) and 0 cal ka BP, so pairs with one ridge slice have longer lags. In North America, pairs of two slices without a penalty are more similar than pairs of two ridge slices, by 0.21 (0.10 to 0.30; `shared`) and 0.16 (0.08 to 0.25; `union_zero`). In Europe they are not more similar: the difference is -0.09 (-0.26 to -0.01; `shared`) and -0.10 (-0.27 to 0.01; `union_zero`), but only few European pairs hold two ridge slices.
- **In Europe, the pairs of one ridge slice and one slice without a penalty steepen the decay.** They are less similar than pairs of two ridge slices, by 0.14 (0.08 to 0.22; `shared`) and 0.16 (0.09 to 0.24; `union_zero`), and have the longest lags. Without these pairs the corrected half-life is 6077 years (3396 to 22,529; `union_zero`) instead of 3791. For `shared` it is 7718 years (3655 to 49,487) instead of 4099, but this value is not identifiable, because the lags span only 1.9 half-lives (`Outputs/Tables/paleo_association_penalty_form_decay_2026-12-26.csv`). The subset also loses long lags. The penalty explains only part of the shorter half-life of the main result: with the same slices refitted without a penalty, all pairs give 4188 (2897 to 7355; `union_zero`) and 4460 years (2971 to 9705; `shared`) (`Outputs/Tables/paleo_association_recovery_decay_summary_2026-12-22.csv`).
- **Only part of the lower similarity of the older North American slices is an effect of the penalty.** In the recovery analysis of 2026-12-22 the same slices were also refitted without a penalty. The following means are exploratory, corrected and not adjusted for sites or taxa, at lags of 2 to 6 kyr (`Outputs/Tables/paleo_association_penalty_form_similarity_2026-12-26.csv`). For `shared`, pairs of two slices without a penalty have a mean similarity of 0.73; pairs of two refitted slices have 0.39 with ridge and 0.43 without a penalty, and pairs with one refitted slice 0.36 and 0.50. For `union_zero` the values are 0.66, 0.33 and 0.30, and 0.28 and 0.37, so for pairs of two refitted slices ridge does not lower the similarity there. The rest of the gap may come from the period or from the smaller number of sites and taxa, which this comparison does not separate.
- **The half-life in North America is not identifiable** in any slice set, because the fitted lags span fewer than two half-lives.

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
