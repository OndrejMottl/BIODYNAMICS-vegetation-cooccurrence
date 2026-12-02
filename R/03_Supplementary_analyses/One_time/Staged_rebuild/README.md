# Staged rebuild on VegVault 2.0.0

## Purpose and backstory

The rebuild on VegVault 2.0.0 runs in phases (`Documentation/Implementation_plans/2026-11-16_model_input_corrections_and_rebuild_plan.md`, Stage B). The fossil-pollen genus and family models are rebuilt first (phase B1), before the trait release and the functional-type classification (B2) and before the modern models (B3). The production stage runners always run every component and every resolution, so this folder holds the driver for the first phase. It also holds the script behind the cost estimate that set the order: the modern genus models are fitted last because their refit is expected to take about 206 GPU hours.

## Status and entry point

Status: one-time driver for phase B1 of the staged rebuild. It rebuilds production stores; run it only after Ondřej's go-ahead.

Run from the repository root:

```powershell
rig run -r 4.5.1 R/03_Supplementary_analyses/One_time/Staged_rebuild/run_fossil_genus_family_rebuild.R
```

Optional arguments: the stages (`preparation`, `fitting` or `both`, default `both`) and the preparation resource profile (`shared` or `dedicated`, default `shared`). For example, `... run_fossil_genus_family_rebuild.R fitting` resumes with stage 03 after an interruption; completed targets are reused.

The cost estimate of the modern genus refit (status: one-time evidence, already run on 1 Dec 2026) only reads stores:

```powershell
rig run -r 4.5.1 R/03_Supplementary_analyses/One_time/Staged_rebuild/estimate_modern_genus_refit_cost.R
```

It writes the four tables and the README in `Documentation/Reports/Model_evaluation/modern_genus_refit_cost_2026-12/`. It needs the CZ trial store before the November corrections, which lies under `Data/Temp/` and may since have been deleted; the saved tables keep its numbers.

## Prerequisites and configuration

- Stage 01 components 01-03 and 07-09 (fossil spatial and temporal preparation), then stage 03 components 01-03 and 07-09 (tuning and final fits), with the current calibrated CV budgets. Stage 02 is not rerun.
- The spatial components get `BIODYNAMICS_PALEO_RESOLUTION_IDS=genus,family` through `run_main_analysis_stage()`; nothing is set in the calling session. With the variable, a component prepares and tunes only those resolutions, requests every target except those that only the functional-type branch needs (`select_pipeline_target_names_for_resolutions()`), and the local component skips the common-regularization sensitivity, which needs every resolution and the modern stores.
- The functional-type branches and the continental functional-type classification targets stay outdated until B2. The store validator will report them; record them in `Documentation/Implementation_inventories/Model_stores/model_store_freshness_ledger.csv` after the run, with the issue responsible for phase B2 as expiry issue, and remove the rows in B2.

## Outputs and interpretation

Production stores under `Data/targets/paleo_spatial_*` and `Data/targets/paleo_temporal_*`. Stage logs and component status files go to `Data/Temp/Main_analysis_execution/` under the stage IDs `01_preparation_fossil_genus_family` and `03_model_fitting_fossil_genus_family`.

## Regeneration and retirement

Retire this folder when Stage B is finished: later full rebuilds use the stage runners in `R/02_Main_analyses/`.
