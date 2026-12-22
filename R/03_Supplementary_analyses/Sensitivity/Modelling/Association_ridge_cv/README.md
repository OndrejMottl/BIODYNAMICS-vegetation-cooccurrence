# Cross-validation check of a ridge covariance penalty

## Purpose and backstory

The recovery refits of [#248] showed that the covariance-penalised fossil-pollen models give sound association matrices both without a covariance penalty and with a pure ridge penalty (`lambda_cov` = 0.1, `alpha_cov` = 1). The production cross-validation, however, only compared the selected candidate (`lambda_cov` = 0.1, `alpha_cov` = 0.5, half lasso) with candidates without a covariance penalty, and the penalty won. It never scored the ridge penalty. This workflow scores it on the same folds, so that the choice between the variants rests on out-of-fold prediction as well as on the ceiling.

For every selected model, the selected production candidate is refitted on each of its stored cross-validation folds with `alpha_cov` changed to 1 and nothing else changed: the same prepared folds, formula, fitting settings, fit seed (900723) and scoring. In `{sjSDM}` the L1 weight of the covariance penalty is `(1 - alpha_cov) * lambda_cov` and the L2 weight `alpha_cov * lambda_cov`, so `alpha_cov` = 1 is pure ridge at the selected penalty strength.

The models are derived from the pinned association records of [#182]: fitted genus models with `lambda_cov` > 0, at least 10 taxa, and a penalty chosen by their own cross-validation (`regularization_source` = `unit_cv`). That gives 50 models (21 temporal slices, 9 regional and 20 local units). The four slices whose penalty was borrowed from a pooled tier have no folds of their own and are left out. Two controls (the European 14 cal ka BP slice and the local unit `eu_r005_l010`) rerun the selected candidate unchanged and must reproduce its stored fold scores.

## Status and entry point

Status: active sensitivity workflow for the January 2027 methods meeting.

`run_association_ridge_cv.R` runs the check, with the stage as its argument: `manifest` (default) fits nothing, `smoke` runs the two control models, `full` runs every selected model. `analyse_association_ridge_cv.R` then writes the tables, with the profile as its argument. Run from the repository root with the pinned R, one GPU job at a time:

```powershell
rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/Association_ridge_cv/run_association_ridge_cv.R smoke
rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/Association_ridge_cv/run_association_ridge_cv.R full
rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/Association_ridge_cv/analyse_association_ridge_cv.R
```

## Prerequisites and configuration

The production stores of the fossil temporal and spatial genus models and the pinned association records in `Outputs/Data/` must exist. Production stores are only read: the runner compares their metadata checksums before and after the run and stops on any change.

The design lives in the `association_ridge_cv` block of `project_paleo_association_ridge_cv` (`Configuration/Profiles/Main/Paleo/association_ridge_cv.yml`), and the smoke profile is `project_paleo_association_ridge_cv_smoke` (`Configuration/Profiles/Validation/association_ridge_cv_smoke.yml`). The block holds the pinned record file, the selection rule, the ridge candidate, the controls, the names of the cross-validation settings targets, the frozen decision rule and the control tolerance. The fits need the GPU and the `{sjSDM}` Python environment, and the go-ahead of the project lead for the full run.

## Outputs and interpretation

The store `Data/targets/paleo_association_ridge_cv/pipeline_paleo_association_ridge_cv` holds:

- `data_association_ridge_cv_fold_metrics`: the new fold scores, with the columns of the production fold metrics and the wall time of each fold;
- `data_association_ridge_cv_control`: per control, the number of folds matched to the stored scores, the largest absolute difference and whether it is reproduced (within 1e-6);
- `data_association_ridge_cv_comparison`: per model, the mean out-of-fold negative log-likelihood per response of the selected, ridge and unpenalised candidates over the CV repeats where both the selected and the ridge candidate have a complete score, their differences (absolute and relative), the spread (SD) of the selected candidate's score across repeats, and the decision flag.

A repeat counts only when every fold fitted, converged and has a finite score, as in the production cross-validation. The decision rule was frozen before the full run: the ridge penalty counts as supported by cross-validation for a model when its mean score exceeds that of the selected candidate by no more than one SD of the selected candidate's score across repeats. With fewer than two complete repeats the SD is not defined and the flag is `NA`. The unpenalised candidate is the stored candidate with `lambda_cov` = 0 and the selected candidate's coefficient and spatial penalties; models without one get `NA`.

`analyse_association_ridge_cv.R` writes `Outputs/Tables/paleo_association_ridge_cv_{comparison,axis_summary,control}_<date>.csv` (the smoke profile writes to `Data/Temp/association_ridge_cv_smoke/`). The full run of 22 Dec 2026 supported the ridge penalty in all 49 models with a verdict, and the project lead decided that the pure ridge penalty becomes the main variant for the covariance-penalised models; the January 2027 methods meeting revisits this only on strong disagreement. The ridge candidate, the selection rule and the decision rule are AI contributions to be declared in the manuscript's AI statement.

## Regeneration and retirement

The store does not track the production stores: the fits read them inside their commands. After a production refit of any selected model, remove the store with `targets::tar_destroy(store = "Data/targets/paleo_association_ridge_cv/pipeline_paleo_association_ridge_cv")` and run again. A rerun with unchanged production stores reuses every finished model, and a failed model does not stop the others. Retire the workflow when the manuscript is submitted, or when the methods decision on the penalised models no longer depends on it. Related: [#248], [#238], [#184], [#182].

<!-- Issue and pull-request links -->

[#182]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/182
[#184]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/184
[#238]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/238
[#248]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/248
