# Association matrix validation

## Purpose and backstory

The manuscript compares the residual association structure of fitted `{sjSDM}` models: the taxon × taxon correlation matrix that remains after the climate and spatial components. Stage 04 component `05_build_association_matrix_records.R` builds one record per expected model with that matrix and the data it was fitted to. Before that code existed, an uncommitted exploration of the June 2026 temporal fits reported the similarity of these matrices between time slices (Spearman correlation of the off-diagonal elements on the shared taxa). The scripts here check that the committed functions reproduce those numbers, so that a difference is found and explained rather than carried into the similarity analyses, and that the stored matrices equal what `sjSDM::getCor()` returns, because the records compute the correlation from the stored `sigma` of each model instead of calling `getCor()`. A third script checks that putting the ridge refits of the covariance-penalised fossil models into the records and the variance tables changed those models and nothing else.

## Status and entry point

Status: active; run when the association-record functions change.

```powershell
rig run -r 4.5.1 R/03_Supplementary_analyses/Validation/Association_matrices/check_temporal_association_reproduction.R
rig run -r 4.5.1 R/03_Supplementary_analyses/Validation/Association_matrices/check_residual_correlation_against_getcor.R
rig run -r 4.5.1 R/03_Supplementary_analyses/Validation/Association_matrices/check_ridge_record_substitution.R
```

## Prerequisites and configuration

Run from the repository root with the pinned R version. The script reads the archived June 2026 temporal stores in `Data/targets/_archive/2026-11-23_june_temporal_fits/` (Europe and America) and the spatial grid. It only reads the stores: it compares the checksum of each store's target metadata before and after the run and stops if any changed. Never run `tar_make()` in the archive. The run takes several minutes on the workers of `future::plan()` set by the script, most of it the permutation nulls of the three modes.

The `getCor()` check reads the latest `data_association_matrix_records` in `Outputs/Data/` and the model stores it names, again read-only with checksums. It needs the sjSDM Python environment, because `getCor()` rebuilds each model in Python. A record with the penalty form `ridge` is compared with its refit in the ridge store.

The substitution check reads the latest records, the pinned records of 19 December 2026 (production fits only), the ridge store, the latest spatial and temporal unit tables and the last tables built from production fits (18 and 17 December 2026). Run it after the records and the two paleo pattern components of stage 04.

## Outputs and interpretation

The script writes to `Documentation/Reports/Model_evaluation/association_matrices_2026-12/`:

- `june_temporal_slice_pair_similarity.csv`: every pair of fitted slices per continent and similarity mode (`union_zero`, `shared`, `rarefied`), computed with `compute_association_pair_similarity()`, with the lag, the shared and union taxon counts, the similarity, the mean and 97.5th percentile of its 999-permutation null and whether it exceeds that null;
- `june_temporal_pair_comparison.csv`: the `shared` pairs next to the preliminary pair values in `Documentation/Manuscript/planning_2026-10/data/lag_similarity.csv` (similarity, null mean, null 97.5th percentile, shared taxa);
- `june_temporal_decay_summary.csv`: the decay fit (S0, floor, half-life, bootstrap intervals over slices) and the long-lag exceedance per continent and mode;
- `june_temporal_covariate_models.csv`: the covariate model per continent and mode, on all pairs and on the pairs used for the decay fit, with OLS p-values (used only for this comparison);
- `june_temporal_reproduction_check.csv`: each reported value (pair similarities, slice and pair counts, half-lives, S0, floors, null 97.5th percentile, exceedance, coefficients and R²) next to the recomputed one, with its tolerance and `flag_matches_rounding`;
- `residual_correlation_getcor_check.csv`: one row per fitted record with the number of taxa and the largest absolute difference from `sjSDM::getCor()`. The script stops with an error when a difference exceeds 1e-5, is not a number, or the dimensions differ;
- `ridge_record_substitution_check.csv`: one row per check of the substitution with the number of values compared and the number that differ. It checks the agreed number of models per penalty form, that records without a refit are identical to the pinned records in every column, that substituted records keep their production inputs and hold the matrix of their refit, that table values of models without a refit did not change, and that the association share of each refit equals the share computed directly from its partition. The script stops with an error when any value differs.

The reported values are: Europe 500 vs 1000 cal yr BP, 0.386 on 56 shared taxa; Europe 500 vs 1500 cal yr BP, 0.413 on 54 shared taxa; 595 slice pairs from 35 slices in Europe and 741 pairs from 39 slices in North America. Slices whose selected model is `NULL` in the archive get the status `model_null` and are not compared. A row that does not match points to a difference between the committed extraction and the exploration; explain it before using the records.

Result of the run on 19 December 2026 (`shared` mode): pair similarities, shared-taxon counts and slice and pair counts match the preliminary values (largest similarity difference 0.0003). The half-lives (2.13 and 2.18 kyr, North America and Europe) and floors (0.116 and 0.096) match the table. The covariate model matches on all pairs, not on the pairs used for the decay fit, so the preliminary model was fitted on all pairs. Three differences remain. S0 is 0.585 and 0.491 against the reported 0.59 and 0.50; a refit on the preliminary pair values gives the same 0.585 and 0.491, so the difference lies in the reported table. The floor intervals are wider because the engine resamples slices, not pairs. The null 97.5th percentile is on average 0.008-0.009 higher than the preliminary one (null means agree within 0.0004), so fewer pairs exceed it (13.5-20 kyr: 44% and 19% against 50% and 31%). The preliminary null code is not in the repository, so the cause cannot be confirmed. A likely cause, inferred from summary statistics only: the pair-by-pair differences in the null mean and the null 97.5th percentile are about as noisy, and the preliminary percentiles about as low, as expected if the preliminary null used about 100 permutations or fewer rather than 999. If so, the exceedance values here are the more accurate ones. The Europe exceedance in this window rests on 36 pairs, so one pair moves it by about 3 percentage points.

## Regeneration and retirement

Rerun after any change to the functions in `R/Functions/Modelling/Association/`; rerun the `getCor()` check after every rebuild of the association records, and the substitution check as long as the ridge refits replace production fits. The similarity, null, decay and covariate statistics come from the tested functions in `R/Functions/Modelling/Association/`, which the stage 04 association-decay component also uses; the check stays useful as long as the June archive exists.
