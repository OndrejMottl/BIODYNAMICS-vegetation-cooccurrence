# Main analyses

This directory is an executable, numbered reproduction workflow. Run exactly one master script in each folder, from `01_Preparation` through `05_Visualisation`. The master scripts run their `_components/` sequentially in isolated R sessions, stream progress, and write logs under `Data/Temp/Main_analysis_execution/`.

For a detailed explanation of what is prepared, calibrated, tuned, fitted, cached, and resumed, read [Main analysis workflow: from raw data to figures](../../Documentation/Materials/main_analysis_workflow_guide.md).

```powershell
Rscript R/02_Main_analyses/01_Preparation/01_run_preparation.R
Rscript R/02_Main_analyses/02_Model_calibration/01_run_model_calibration.R
Rscript R/02_Main_analyses/03_Model_fitting/01_run_model_fitting.R
Rscript R/02_Main_analyses/04_Synthesis/01_run_synthesis.R
Rscript R/03_Supplementary_analyses/Sensitivity/Modelling/Association_ceiling/analyse_association_ceiling.R
Rscript R/02_Main_analyses/05_Visualisation/01_run_visualisation.R
```

The ceiling script between stages 04 and 05 corrects the temporal decay for the reproducibility of the association matrices, which stage 05 draws as a supplementary figure. The main result on the speed of change compares refits on separate groups of sites (stage 03 component 11, stage 04 component 07, stage 05 component 09) and does not depend on that script. It needs its finished refit store (`run_association_ceiling.R` in the same folder), the ridge store of stage 03 and the pair table of the recovery analysis (`analyse_association_recovery.R` in the folder `Association_recovery`), and belongs to the supplementary analyses only by its location.

The stages are deliberately action-specific. Preparation never fits a model. Calibration consumes only cached folds and publishes independent CV budgets. Model fitting uses those budgets and resumes existing target stores. Synthesis never launches fitting, and visualisation consumes completed model and synthesis products.

Rerun the same master script after interruption. `{targets}` reuses completed preparation and fitting work, accepted calibration representatives are reused, and every failed component has its own log. Use scripts under `_components/` only to recover or inspect a specific analysis; they are not additional mandatory steps.

Expected insufficient-data units are recorded and skipped. Missing preparation evidence, unpublished calibration budgets, incompatible legacy model artifacts, or unexplained target errors stop the dependent stage with a message naming the prerequisite master script.

The one-time migration from historical shared CV/final budgets is not part of clean reproduction. Its audit and invalidation utilities live under `R/03_Supplementary_analyses/One_time/Cross_validation/Fit_budget_migration/`.
