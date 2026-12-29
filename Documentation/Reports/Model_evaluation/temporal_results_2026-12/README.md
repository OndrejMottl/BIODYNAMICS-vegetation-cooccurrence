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

## Main result on the speed of change (2026-12-27)

Slices share most of their sites. Chance patterns at a shared site make slices close in time look alike, and this fades with the lag, so it looks like change. Therefore the sites of each continent were divided into two groups that both cover the continent, the genus models of 1 to 11 cal ka BP were refitted in each group, and slices were compared only between the groups. This was done for four divisions of the sites, and the results are averages over them. With the refits for the intervals and for a check with another way of dividing the sites, there are 2112 refits, and all converged.

| 95% interval in brackets | Europe | North America | Europe minus North America |
| --- | --- | --- | --- |
| Similarity retained after 5 kyr (main number) | 0.77 (0.69 to 0.85) | 0.93 (0.87 to 0.99) | -0.16 (-0.26 to -0.06) |
| Speed, loss rate per kyr | 0.073 (0.042 to 0.104) | 0.019 (-0.001 to 0.038) | 0.054 (0.020 to 0.089) |
| Speed with a separate quality of each slice (not judged by the rule) | 0.061 (0.041 to 0.082) | 0.014 (0.002 to 0.026) | 0.047 (0.025 to 0.069) |

- **The two continents differ:** in Europe, associations among the analysed genera changed more within the same time.
- **North America is a borderline case, and change there is not counted as shown.** The interval of the speed includes 0. The intervals of the other two measures exclude no change only narrowly, and one of ten invented data sets without any change gave a retained similarity as low as the real one. No ratio of the two speeds is given for this reason.

**Measures.** The similarity retained is the similarity of slices 5 kyr apart divided by the agreement of the two groups about the same slice, so that 1 means no change. The speed comes from an exponential curve, similarity = exp(a - speed x lag), fitted by least squares to the pairs at least 2 kyr apart. The pairs are not independent, because each slice occurs in many of them. The curve therefore only describes the data, and its own standard errors are not used.

**Intervals.** Each continent is divided into ten regions of sites. Each region is left out in turn, from both groups and from all slices, the models are refitted, and the interval follows from the spread of the ten results (t distribution, 9 degrees of freedom).

**Checks on invented data** (`R/03_Supplementary_analyses/Sensitivity/Modelling/Association_change_checks/`; the rules were fixed before the runs):

- **The intervals hold.** For the similarity retained and the speed, 91 to 98% of the 95% intervals held the true value in five scenarios (`paleo_association_change_interval_check_2026-12-27.csv`).
- **`sjSDM` finds little false change.** In ten invented data sets per continent without any change, the mean false speed was 0.007 per kyr in Europe (-0.002 to 0.016) and -0.002 in North America (-0.007 to 0.002). The European value is above the limit of 0.005 set beforehand, so it is reported here beside the real speed of 0.073; it is about a tenth of it. The mean similarity retained was 1.00 in Europe and 0.98 in North America, within the limit (`paleo_association_change_unchanged_check_2026-12-27.csv`).
- **Mixed models were tried and are not used for inference.** Models with a random effect for each slice, without and with a correlation in time, give speeds close to those above (Europe 0.074 and 0.078, North America 0.014 and 0.014). Their own 95% intervals are too narrow: they held the true value in only 47 to 63% and 75 to 87% of the invented data sets, against 93 to 98% for the intervals from leaving out regions. The model with the correlation in time was also usable in only 66 to 84% of the fits (`paleo_association_change_mixed_models_2026-12-27.csv`, `paleo_association_change_mixed_model_check_2026-12-27.csv`).

**Two periods, exploratory.** The speeds for 1 to 6 and 6 to 11 cal ka BP are 0.072 and 0.074 per kyr in Europe, and 0.002 and 0.035 in North America. They are in the table only, because the older period failed the check: its speed is too high by 0.005 to 0.015 per kyr in the invented data. The periods were chosen after seeing the data.

**Limits:**

- The result holds for genera with at least 5 presences and 5 absences in each group, and for 1 to 11 cal ka BP. It says nothing about rare genera or the Late Glacial.
- The intervals cover the choice of sites, not the choice of genera.
- The check of the intervals uses a fast stand-in for `sjSDM` (correlations of presences after removing a spatial trend).
- The invented data for the false change are noisier than the real data: the two groups agree less about the same slice (0.67 to 0.69, against 0.85).
- Whether `sjSDM` recovers a true change in full was not tested.
- The approach was chosen after two earlier models of the pairs had failed a check of the same kind.
- Shared sites are controlled, and all slices use the same penalties, none on the covariance. The number of genera per slice is not controlled yet ([#186]).
- The window ends at 11 cal ka BP because older slices have too few sites to divide. At 12 cal ka BP in Europe, only 9 to 10 genera reach 5 presences and absences in both groups.

The tables are `Outputs/Tables/paleo_association_change{,_retained,_pairs,_regions_left_out,_refits}_2026-12-27.csv`, and the figure is `Outputs/Figures/Temporal_association/paleo_association_change_2026-12-27.png` (and `.pdf`). They are written by stage 04 component `07_analyse_paleo_association_change.R` and stage 05 component `09_plot_paleo_association_change.R`, from the refits of stage 03 component `11_fit_paleo_association_site_groups.R`.

## Supplementary: association decay of 2026-12-26, not corrected for shared sites

This older analysis compares slices that share most of their sites, so part of its decay is not change (see the main result above). It stays in the supplement because it alone covers the Late Glacial. It replaces the decay of 2026-12-19.

The decay of the similarity of residual association matrices with the lag between time slices was rebuilt on 2026-12-26 from the association records of 2026-12-25 (`Outputs/Tables/paleo_temporal_association_*_2026-12-26.csv`), and its correction for the reproducibility ceiling was extended to all fitted slices (`Outputs/Tables/paleo_association_ceiling_corrected_*_2026-12-26.csv`). These tables replace those of 2026-12-19 to 2026-12-21, in which the 25 slices with a covariance penalty had nearly empty matrices.

- **Main slice set of this analysis:** all fitted slices, ceiling-corrected (`slice_set` = `all_fitted`, `similarity_scale` = `ceiling_corrected`).
- **Sensitivity analysis:** the slices without a covariance penalty (`unpenalised`). Their values are identical to those of 2026-12-19 and 2026-12-21.

Half-life in years with its 95% bootstrap interval, `union_zero` similarity:

| Slices | Europe | North America |
| --- | --- | --- |
| All fitted, ceiling-corrected | 3791 (2556–7034) | 10,481 (5196–77,610), not identifiable |
| All fitted, uncorrected | 3835 (2586–7187) | 10,736 (5166–81,329), not identifiable |
| Without a covariance penalty, ceiling-corrected | 5544 (3132–13,669) | 26,583 (2428–338,517), not identifiable |
| All fitted with the half-lasso fits (2026-12-19), uncorrected; replaced | 5293 (3213–33,769) | 9083 (3584–131,583), not identifiable |

**Loss of similarity per kyr, not corrected for shared sites.** The half-life depends strongly on the fitted floor, so it does not measure how fast the similarity falls. The loss of corrected similarity per kyr, averaged over lags of 2 to 10 kyr, does (`Outputs/Tables/paleo_association_ceiling_corrected_decay_loss_2026-12-27.csv`; with the refits without a penalty: `paleo_association_penalty_form_decay_2026-12-27.csv`, 95% bootstrap interval):

| Slices | Europe, `shared` | Europe, `union_zero` | North America, `shared` | North America, `union_zero` |
| --- | --- | --- | --- | --- |
| All fitted | 0.049 (0.035–0.063) | 0.050 (0.037–0.064) | 0.037 (0.026–0.051) | 0.041 (0.028–0.056) |
| All fitted, ridge slices refitted without a penalty | 0.050 (0.037–0.063) | 0.049 (0.037–0.063) | 0.030 (0.023–0.043) | 0.035 (0.024–0.049) |
| Without a covariance penalty only | 0.057 (0.038–0.071) | 0.058 (0.045–0.070) | 0.023 (0.013–0.035) | 0.027 (0.018–0.038) |

In Europe the loss is about the same in all slice sets, although the half-lives differ almost twofold. In North America it can be estimated although the half-life cannot, but it is lower without the older slices. The intervals use the converged bootstrap fits only (600 to 949 of 999 in North America for the first and third row) and are somewhat too narrow there. The number of sites is not controlled in any of these values: the older slices have far fewer sites, which lowers similarity by itself ([#186]).

Four limits apply to this analysis. The differences between pairs in the first two are on the ceiling-corrected scale and hold at the same lag, number of sites, number of shared taxa and data coverage (`Outputs/Tables/paleo_association_penalty_form_covariates_2026-12-26.csv`; 95% bootstrap interval in brackets).

- **Penalty form and age are tied.** The ridge slices are those from 12.5 cal ka BP on (to 16 cal ka BP in Europe and 19.5 cal ka BP in North America) and 0 cal ka BP, so pairs with one ridge slice have longer lags. In North America, pairs of two slices without a penalty are more similar than pairs of two ridge slices, by 0.21 (0.10 to 0.30; `shared`) and 0.16 (0.08 to 0.25; `union_zero`). In Europe they are not more similar: the difference is -0.09 (-0.26 to -0.01; `shared`) and -0.10 (-0.27 to 0.01; `union_zero`), but only few European pairs hold two ridge slices.
- **In Europe, the pairs of one ridge slice and one slice without a penalty steepen the decay.** They are less similar than pairs of two ridge slices, by 0.14 (0.08 to 0.22; `shared`) and 0.16 (0.09 to 0.24; `union_zero`), and have the longest lags. Without these pairs the corrected half-life is 6077 years (3396 to 22,529; `union_zero`) instead of 3791. For `shared` it is 7718 years (3655 to 49,487) instead of 4099, but this value is not identifiable, because the lags span only 1.9 half-lives (`Outputs/Tables/paleo_association_penalty_form_decay_2026-12-27.csv`). The subset also loses long lags. The penalty explains only part of the shorter half-life of all fitted slices: with the same slices refitted without a penalty, all pairs give 4188 (2897 to 7355; `union_zero`) and 4460 years (2971 to 9705; `shared`) (`Outputs/Tables/paleo_association_recovery_decay_summary_2026-12-22.csv`).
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

[#186]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/186
[#207]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/207
[#231]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/pull/231
[#238]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/238
[#252]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/252
