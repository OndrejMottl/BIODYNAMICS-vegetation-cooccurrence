# Selection of the sjSDM penalties in the fossil models

**Status, 29 December 2026:** a defect in how the penalties are selected. The fitted models of the time slices with many sites use climate and spatial penalties that their own cross-validation rejects. The selection is corrected for the time slices and their models are being refitted; the spatial models still have the defect. The effect on the ecological results has not been measured yet.

## How the penalties are selected

Every tuning fit is the full sjSDM: climate, spatial eigenvectors and associations between taxa. Each of the three parts has a penalty of 0 or 0.1 (half lasso, half ridge), which gives eight settings. The fits predict held-out sites, and the loss is the joint negative log-likelihood per observation.

Tuning runs in three rounds, each with a new division of the sites into folds: eight settings, then four, then two. The settings that stay after a round are common to a tier, that is to all slices of a continent or all units of one spatial extent. They are the settings with the lowest mean loss over all units of the tier (`aggregate_sjsdm_tuning_by_tier()` and `select_sjsdm_staged_survivors()`). Each unit then chooses between the last two.

## What is wrong

The mean is taken over raw losses. In Europe and North America, a few old slices with few sites, and the 0 cal ka BP slice of Europe, have losses up to about six times larger than the others, so they decide which settings stay for the whole continent. These slices prefer penalties on climate and space. The slices with many sites do not, but the settings without these penalties are dropped before those slices can choose them.

On both continents the last two settings penalise climate and space, and differ only in the penalty on the associations.

## Extent

First tuning round, the only one in which every unit has all eight settings. "Best setting" is the one with the lowest held-out loss in that round.

| Models (genus level) | Units | Best setting dropped | Median excess loss | Mean AUC, best setting | Mean AUC, better finalist |
| --- | --- | --- | --- | --- | --- |
| Europe, 1-11 cal ka BP | 21 | 21 | 11.1 % | 0.79 | 0.64 |
| Europe, other ages | 12 | 1 | 0 % | 0.71 | 0.70 |
| North America, 1-11 cal ka BP | 21 | 21 | 5.4 % | 0.78 | 0.67 |
| North America, other ages | 15 | 4 | 0 % | 0.77 | 0.76 |
| Spatial, continental | 3 | 2 | 9.5 % | 0.77 | 0.65 |
| Spatial, regional | 17 | 5 | 0 % | 0.72 | 0.68 |
| Spatial, local | 56 | 9 | 0 % | 0.70 | 0.69 |

Family and functional-type models are in the tables below. All tuning fits of the temporal models converged.

## What this may affect

This part is inferred, not tested. Shrunken climate and spatial effects can leave shared responses to climate unexplained, and the model can then assign them to associations between taxa. The biotic share of the explained variation, the association matrices and the speed at which they change may all be affected.

The check proposed earlier for the step in the biotic share at 12 cal ka BP compares only the two final settings. Both penalise climate and space, so that check cannot show this problem.

## Pilot of finer penalties

Six slices, first division into folds, other settings as in the models. A pure ridge penalty was compared with the mixed form (half lasso, half ridge, on climate and space). All 570 fits of the first pilot and all 240 of the second converged, and refits of the two settings that were stored reproduced their losses exactly.

| Slice | Sites | Current setting | Best of the old settings | Best mixed form | Best ridge | Ridge strength |
| --- | --- | --- | --- | --- | --- | --- |
| Europe, 2 cal ka BP | 646 | 0.155 | 0.138 | 0.1368 | 0.1359 | 0.001 |
| Europe, 8 cal ka BP | 531 | 0.152 | 0.140 | 0.1346 | 0.1347 | 0.003 |
| Europe, 15.5 cal ka BP | 44 | 0.304 | 0.304 | 0.3001 | 0.2973 | 0.3 |
| North America, 2 cal ka BP | 361 | 0.191 | 0.181 | 0.1699 | 0.1699 | 0.001 |
| North America, 8 cal ka BP | 295 | 0.204 | 0.197 | 0.1780 | 0.1776 | 0.003 |
| North America, 16 cal ka BP | 47 | 0.278 | 0.278 | 0.2760 | 0.2727 | 0.1 |

Values are mean losses over five folds; smaller is better. The mixed and ridge columns use the same strength on all three parts of the model. The slices with many sites do best with weak penalties, the slices with few sites with strong ones, and ridge is never worse than the mixed form by more than one standard error over the folds.

## Correction for the time slices

- **Own choice:** every slice chooses from its own losses. No setting is dropped because of another slice.
- **Finer strengths:** 0, 0.001, 0.003, 0.01, 0.03, 0.1, 0.3 and 1, as a pure ridge penalty on all three parts.
- **Few data:** a slice without its own cross-validation takes one common strength from the slices with fewer than 200 sites, after dividing out the size of each slice's loss.

The rounds are described in `Documentation/Materials/main_analysis_workflow_guide.md`. The models fitted with the old selection are kept, with checksums, in `Data/targets/_archive/2026-12_pooled_penalty_selection/`; the association records of 19 December 2026 and the results based on them belong to those models.

## Limits of this diagnosis

- One division into folds only, because dropped settings were not run again.
- The best of eight settings is chosen on the same losses that are compared, so the excess loss is slightly overestimated.
- Only penalties of 0 and 0.1 were tested. An intermediate value may be better than both.

## Files

- `penalty_selection_by_unit.csv`: best setting, dropped or not, losses and AUC of every unit.
- `penalty_selection_summary.csv`: the summary by group of models.
- Script: `R/03_Supplementary_analyses/Sensitivity/Modelling/Penalty_selection/diagnose_penalty_selection.R`. It only reads the model stores.

The diagnosis and this text were prepared with an AI assistant (Claude) and need the researcher's check.
