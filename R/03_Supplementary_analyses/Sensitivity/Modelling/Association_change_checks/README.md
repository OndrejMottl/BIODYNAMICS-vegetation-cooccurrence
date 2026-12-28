# Checks of the speed of change of plant associations on invented data

## Purpose and backstory

The main result on the speed at which plant associations change (stage 04 component `07_analyse_paleo_association_change.R`) rests on assumptions that the real data cannot test. This workflow tests them, and one alternative, on invented data, where the truth is known:

- **Interval check:** do the 95% intervals, from leaving out ten regions of sites in turn, hold the true value?
- **Unchanged associations:** does sjSDM itself find change where there is none?
- **Mixed models:** would a mixed model of the pairs of slices give valid intervals by itself, so that no region must be left out?

Earlier models of the pairs of slices (a GLM with a bootstrap over slices, and mixed models with slice effects) failed a check of the same kind, because slices share most of their sites. The main analysis therefore compares slices between two groups of sites that share no site ([#186]). Datasets within `max_site_distance_km` (10 km) of each other stay in one group, because they have nearly the same community and predictors.

## Status and entry point

Status: active sensitivity workflow. Run from the repository root with the pinned R:

```powershell
rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/Association_change_checks/run_association_interval_check.R full
rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/Association_change_checks/run_association_mixed_model_check.R full
rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/Association_change_checks/run_association_unchanged_check.R full
```

The interval check needs the processor only (about 20 min); its stage is `full` (default) or `smoke`. The mixed-model check has the same stages, takes about 3 min and must follow the interval check, because it reads its invented data sets and their truth. It also reads the newest table of pairs from stage 04 component 07. The check on unchanged associations needs the GPU for about 1.5 h and the go-ahead of the project lead; its stage is `manifest` (default, fits nothing), `smoke` or `full`.

## Prerequisites and configuration

All checks read the pinned association records of 19 December 2026 in `Outputs/Data/`; the check on unchanged associations also reads the production stores of the fossil temporal models, which are compared before and after the run. The settings and the pass rules are in the profiles `project_paleo_association_change_checks` and `project_paleo_association_change_checks_smoke`. The rules were fixed before the runs; the limits of the two shorter periods were added before their first test.

**Interval check.** Presence data are invented at the real sites, for the real slices and with the real prevalences. They come from six latent factors whose loadings change at a known rate, in five scenarios per continent: no change, slow change, fast change, strong spatial structure, and change that levels off. Each of 300 worlds per scenario is analysed exactly as the real data. The associations are not fitted with sjSDM but come from a fast stand-in: the correlation of presences after removing a quadratic spatial trend. The truth is the same measure from two independent sets of 6000 sites, for the taxa that the analysis uses. It is not the programmed loss of similarity: in the scenario without change, the measure of the large sets can still show a small change. "Holds the true value" therefore means that the interval holds what the measure would give with very many sites, not that it holds the programmed change. A measure passes a scenario when at least 90% of the intervals hold the truth and the median error is within the limit (0.03 for the retained similarity; for speeds 0.005 per kyr or 10% of the truth, whichever is larger).

**Mixed models.** Three Gaussian models with a log link are fitted with `glmmTMB` (the first with `glm`) to the real pairs and to the invented data sets of the interval check: the curve alone (`curve`), with one random effect per slice to which both slices of a pair contribute (`slice_effects`), and with an exponential correlation between pairs of similar ages in addition (`slice_effects_time`). Each is judged by its own 95% interval and the pass rule for the speed, and at least 95% of its fits must be usable. The rule was fixed before the fits.

**Unchanged associations.** Ten communities per continent are invented with the same loadings and the same responses to climate in every slice, at the real sites, with the real climate and the real number of presences of every taxon. sjSDM is fitted to both groups of sites with the production settings (440 refits). The true speed is 0 and the true retained similarity is 1. The mean false speed may be at most 0.005 per kyr and the mean retained similarity at least 0.97; otherwise the false change is reported beside the real one.

## Outputs and interpretation

- `Outputs/Tables/paleo_association_change_interval_check_<date>.csv`: coverage, median error and verdict per scenario, continent (and their difference) and measure; `..._interval_check_runs_<date>.csv` holds every run.
- `Outputs/Tables/paleo_association_change_mixed_models_<date>.csv`: the three models of the real pairs; `..._mixed_model_check_<date>.csv`: coverage, share of usable fits and verdict; `..._mixed_model_check_runs_<date>.csv` holds every run.
- `Outputs/Tables/paleo_association_change_unchanged_check_<date>.csv`: mean false change with a t interval and the verdict; `..._unchanged_check_data_sets_<date>.csv` holds every invented data set.
- Smoke results go to `Data/Temp/association_change_checks_smoke/` and to a separate store. They have no meaning beyond the code path.

**Results of 2026-12-27.** The retained similarity and the speed pass in every scenario. The speed of the older of two periods fails (it is too high by 0.005 to 0.015 per kyr), so the two periods are given in the tables only. No mixed model passes: the intervals hold the true value in 47 to 63% (`slice_effects`) and 75 to 87% (`slice_effects_time`) of the data sets. sjSDM finds a false speed of 0.007 per kyr in Europe, above the limit of 0.005, and none in North America. The numbers are in `Documentation/Reports/Model_evaluation/temporal_results_2026-12/README.md`.

Limits: the interval check uses the stand-in, not sjSDM. The invented data of the check on unchanged associations are somewhat noisier than the real data (agreement of the two groups about the same slice 0.67 to 0.69 on average, against 0.85). No check shows whether sjSDM recovers a true change in full.

## Regeneration and retirement

Rerun all checks when the design of the main analysis changes (ages, division of the sites, regions, taxon limit). The refit store does not track the production stores; remove it before a rerun after a production refit. Retire the workflow when the manuscript is published.

<!-- Issue and pull-request links -->

[#186]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/186
