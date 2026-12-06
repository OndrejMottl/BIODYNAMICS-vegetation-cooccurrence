# Plan: calibrate and publish each analysis × resolution group on its own

**Status:** approved by Ondřej on 5 Dec 2026, with decisions 1–5 as recommended. Implemented on branch `scoped-calibration` (created from `main` at `c36bb5c9`) and in review as a draft pull request; not merged yet.

## Context

B1 fitting (fossil genus and family, 5 Dec 2026) stopped at the production calibration check before any model was fitted. All 8 fossil genus/family calibration representatives hold October evidence (signature version 4) whose input hash no longer matches the prepared folds built on VegVault 2.0.0. The 13 Oct 2026 safeguards audit had already marked the fossil spatial representatives `incompatible_inputs`. The rebuild plan assumed Stage 02 could be skipped; the Stage 02 rule "never replace signatures to force reuse" says otherwise.

Stage 02 cannot be run for the fossil groups alone today:

- the inventory scans every analysis, so the modern and fossil functional-type stores (not re-prepared until B2/B3) block it;
- publication is all or nothing: it needs every representative accepted and all three temporal budgets, then rewrites all six `model_tuning_*.csv` files, `temporal.yml` and one global provenance row;
- the fitting check covers every resolution of a profile, so fossil spatial fitting also demands a valid functional-type representative, although B1 fits only genus and family;
- the fitting check confirms that matching evidence exists, but not that the published budget is the one the evidence accepted.

The calibrations themselves are already independent: one GPU job and one evidence folder per representative, with representatives and inherited budgets confined to analysis × tier × resolution.

**Outcome:** every analysis × resolution group can be inventoried, calibrated, published and checked on its own, and the default with no scope set behaves exactly as now. B1 then needs one scoped calibration run (fossil spatial genus, fossil spatial family, fossil temporal genus) before fitting.

Decided with Ondřej (5 Dec): the smallest separately publishable unit is the **analysis × resolution group**, giving seven groups:

- `paleo_spatial_genus`, `paleo_spatial_family`, `paleo_spatial_functional_type`;
- `modern_spatial_genus`, `modern_spatial_family`, `modern_spatial_functional_type`;
- `paleo_temporal_genus`, which covers all three continents. Asia can't be calibrated, because its most complex time slice had only 21 locations, so it takes the most conservative accepted budget of the same stratum, which is currently America's. That fallback needs the Europe and America results first (see decision 5).

## Previous calibration values: what can and cannot speed this up

- **Starter rung: not worthwhile.**
  - The ladder accepts the lowest rung that passes. In October, 7 of the 8 fossil genus/family representatives were accepted at rung 1, the lowest; temporal America was accepted at rung 2.
  - Starting at the previous rung would save nothing for seven of them and about 4 GPU-minutes for America.
  - Starting higher can only change the result upwards, to a bigger budget than necessary. It would also need a change to the hash and checkpoint contract (`run_sjsdm_cv_calibration_benchmark.R:104-165`, `compute_sjsdm_cv_calibration_hashes.R`).
- **Warm-starting weights: not possible.** Every rung is a fresh seeded `sjSDM` fit; seeds don't depend on the rung, and nothing passes initial weights.
- **October checkpoints: not reusable.** The result, ladder and work signatures all include fold content, so each one stops with an error under changed folds (worker:418-430, benchmark:212-224, rung:184-200).
- **What the October values are good for:**
  - **A cost forecast.** It's about 68 fits per representative and 0.2–1.05 GPU-hours each, roughly 3.7 GPU-hours for all 8 at October data sizes (from `fit_attempts.csv`). The 2.0.0 data may be larger, so plan for 4–10 h.
  - **A before/after check.** The run summary compares each new accepted budget with October's, so an unexpected jump stands out.
- **Optional runaway cap.** The existing `maximum_budget_order` could stop a representative that climbs the ladder unexpectedly, without changing the acceptance criteria or signatures. Recommendation: don't use it. Rung 1 was enough in October, and a capped run without an accepted budget can't be published anyway.

## Approach

All changes are in Stage 02 component scripts, Stage 03 component scripts, the B1 driver and new functions. A static check found that none of the functions changed or wrapped is called by a fossil-store target. These include:

- `select_sjsdm_cv_calibration_representatives()`;
- `resolve_sjsdm_cv_calibration_budgets()`;
- `validate_sjsdm_cv_calibration_evidence()`;
- `validate_sjsdm_cv_production_calibration()`;
- `run_sjsdm_tuning_sequence()`;
- `validate_sjsdm_cv_preparation_freshness()`;
- `run_main_analysis_stage()`.

That satisfies the fossil-store freeze rule. Existing function bodies stay unchanged; new behaviour goes into new functions.

Publishing budgets doesn't invalidate preparation. `config_model_fitting` drops `fit_budget` (`pipe_segment_config_model.R:231`, `pipe_segment_config_model_by_resolution.R:123`), so only `config_sjsdm_cv_fitting` and the tuning/fit targets downstream of it change.

### 1. Scope variable

- **New function `resolve_sjsdm_cv_calibration_group_ids()`** in `R/Functions/Modelling/Cross_validation/`.
  - It parses `BIODYNAMICS_CALIBRATION_GROUP_IDS`, a comma-separated list of group IDs; empty means all seven.
  - It's modelled on `R/Functions/Pipeline/Configuration/Runtime/resolve_paleo_spatial_resolution_ids.R`: unknown or duplicated IDs are errors.
- **New function `filter_sjsdm_cv_calibration_groups()`.** It keeps the rows of any table with `analysis_id` and `resolution_id` whose group is in scope. The inventory, master, publication and fitting check all use it.
- The master sets nothing itself. Subprocesses started by `run_main_analysis_stage()` inherit the variable (`run_main_analysis_stage.R:141-150`).

### 2. Inventory (`_components/01_build_sjsdm_cv_calibration_inventory.R`)

- Restrict `data_spatial_sources` and the temporal profiles to the scope.
- Check blocking preparation status (around line 471) and representative freshness (around 516-551) only within the scope.
- **New function `save_sjsdm_cv_calibration_group_rows()`.** It merges scoped rows into a global CSV: rows of in-scope groups are replaced, all other rows stay byte-identical. It reads with explicit column types, because the October publication broke on all-NA columns.
  - Used for `calibration_unit_inventory.csv`, `calibration_representatives.csv` and the two blocker CSVs.
  - Stage 03 regional/local components and `pipeline_sjsdm_common_regularization_sensitivity.R` read the global inventory, so out-of-scope rows must survive.

### 3. Master (`01_run_model_calibration.R`)

- Run the C02 worker only for the in-scope representatives.
- Before calibrating, classify each in-scope representative's existing evidence with `validate_sjsdm_cv_calibration_evidence()`.
- **New function `save_sjsdm_cv_calibration_evidence_archive()`.** For evidence that is `incompatible_inputs`, it moves the representative's folder to `Data/Temp/Sjsdm_cv_calibration/_archive/<run_id>_incompatible_inputs/` and lists what it moved. The README requires this archive step, and the folder is moved, never deleted. `compatible_legacy` keeps using the existing verified migration.
- Run C03, then 04 (configuration generation) and 05 (configuration check), unchanged in order.
- At the end, write a run summary to `Documentation/Reports/Model_calibration/sjsdm_cv_fit_budget/scoped_runs/<run_id>/`. It holds the scope, the representatives, wall time per representative, and each new accepted budget beside the archived October budget.

### 4. Publication (`_components/03_publish_sjsdm_cv_fit_budgets.R`)

- Check freshness and evidence for in-scope representatives only. Block publication only on in-scope blockers.
- Resolve budgets with the existing `resolve_sjsdm_cv_calibration_budgets()` on the in-scope units only.
- **New function `save_sjsdm_cv_spatial_fit_budgets()`.** It turns the 14 Oct precedent (`Data/Temp/local_recalibration_publish_20261014.R`) into a tracked, tested function.
  - It updates only the five `cv_n_*` columns of rows in in-scope groups, in each affected `model_tuning_<analysis>_<res>.csv`.
  - It asserts that every other row and column is value-identical before replacing a file, and keeps a backup.
- Temporal publication into `temporal.yml` runs only when `paleo_temporal_genus` is in scope. The "all three temporal budgets" assertion then applies within that group.
- `assigned_production_budgets.csv` is merged by group with `save_sjsdm_cv_calibration_group_rows()`.
- `budget_publication_provenance.csv` becomes one row per group, with a `group_id` column. Stage 03 (`01_run_model_fitting.R:44`) only checks that it exists; stage 05 uses its modification time. Register the format change in the persisted-contract inventory.

*Note, 5 Dec 2026:* the format change was not registered in `r_persisted_contract_migration_v1.csv`. That register records only the earlier target renames, and no code reads the provenance columns. The change is documented in the Stage 02 README instead; Ondřej approved this at the review of the implementation.

### 5. Fitting check (stage 03 components)

- **New function `validate_sjsdm_cv_production_calibration_for_resolutions(profile_id, resolution_ids = ...)`.**
  - The default for `resolution_ids` is `resolve_paleo_spatial_resolution_ids()` for fossil spatial profiles, and all resolutions otherwise.
  - It filters `calibration_representatives.csv` to those groups and passes them to the existing `validate_sjsdm_cv_production_calibration(data_representatives = ...)`.
  - For temporal profiles it takes the required representatives from `cv_budget_source_scale_id` in `assigned_production_budgets.csv`, so Asia is checked through America.
- **New function `validate_sjsdm_cv_published_budgets()`.** The wrapper above calls it. It recomputes the assignment from the accepted evidence with `resolve_sjsdm_cv_calibration_budgets()` and compares it with the published CSV row or YAML block. A mismatch stops fitting, which closes the gap described in the context.
- Pass the wrapper as `validate_calibration_function` in all nine fitting components (`R/02_Main_analyses/03_Model_fitting/_components/01`–`09`). The call at `run_sjsdm_tuning_sequence.R:205-212` stays unchanged.

### 6. B1 driver and documentation

- `R/03_Supplementary_analyses/One_time/Staged_rebuild/run_fossil_genus_family_rebuild.R`:
  - Stages become `preparation`, `calibration`, `fitting` or `all` (default `all`).
  - `calibration` runs `01_run_model_calibration.R` with `BIODYNAMICS_CALIBRATION_GROUP_IDS=paleo_spatial_genus,paleo_spatial_family,paleo_temporal_genus`.
  - Each spatial component's printed recovery command must include `BIODYNAMICS_PALEO_RESOLUTION_IDS` (the 4 Dec rerun had to add it by hand).
- Stage 02 README: a section "Calibrating part of the project", with the group IDs, what stays untouched, and the archive step.
- Staged rebuild README, and the B1 section of `Documentation/Implementation_plans/2026-11-16_model_input_corrections_and_rebuild_plan.md`: B1 gains a calibration step, and the line "Stage 02 (calibration) is not rerun" is corrected.
- Save this plan as `Documentation/Implementation_plans/plan_scoped_calibration_2026-12-05.md`, as the project's planning convention asks.

## Decisions (recommended answers; open for Ondřej)

1. **Archive incompatible in-scope evidence automatically** (moved, logged in the run summary). Recommended, because the README requires the archive before a restart and a move is reversible.
2. **No runaway cap.** Recommended, because October needed only rung 1 and a capped result can't be published.
3. **Budget consistency check for the modern components too.** Recommended, because the same gap exists there and B3 will recalibrate modern anyway.
4. **The Stage 03 master's global inventory check (`01_run_model_fitting.R:77-92`) is a follow-up issue, not part of this PR.** Recommended, because B1 calls components through its own driver and this keeps the PR focused.
5. **Keep the conservative fallback for units that can't be calibrated**, for example temporal Asia. This is the existing rule in `resolve_sjsdm_cv_calibration_budgets.R`: the highest accepted budget order within the same analysis × tier × resolution.
   - Recommended, because a larger budget can only cost fitting time, never weaken convergence, and Asia's data are tiny, so the extra time is small.
   - The new scoped inventory re-checks Asia's eligibility on the 2.0.0 data.
   - Whether a 21-location temporal Asia analysis belongs in the paper is a separate scientific question, not part of this plan.

## Work order

1. Branch from `main`.
2. Write tests first (TDD):
   - each new function;
   - scoped versus default behaviour of the inventory and publication, with fixture CSVs showing out-of-scope rows unchanged;
   - the fitting-check wrapper: genus/family scope skips functional type; temporal Asia is checked through America; a mismatched published budget is rejected.
3. Implement sections 1–6.
4. Run the architecture generators and `Document_functions.R`, then `check_r_architecture.R`.
5. Draft PR, with an independent review (`/pr-review`) before merging.

## Verification

- **Full test suite:** with R 4.5.1 first on `PATH`, run `Rscript R/03_Supplementary_analyses/Testing/Run_tests.R`. Expect 0 failures.
- **Architecture checker:** 0 blocking findings.
- **CZ smoke run** (mandatory): `Rscript R/03_Supplementary_analyses/Testing/Smoke/run_cz_pipelines.R` with `RSTUDIO_PANDOC` set to Quarto's pandoc. Exit 0, no errored targets.
- **Read-only checks on production:**
  - With the scope set to the three fossil groups, the inventory selects only fossil genus/family representatives and doesn't stop on modern or functional-type stores. This needs a dry-run switch, or a run against copies of the report CSVs.
  - `Data/Temp/check_fossil_calibration_compatibility.R` still reports the 8 October results as incompatible; this is expected before recalibration.
- **Default behaviour unchanged:** with no scope set, a test fixture run gives the same inventory and publication outputs as now.

## After merging (each step needs Ondřej's go-ahead)

1. Scoped calibration of the three fossil groups, unattended. October sizes give about 4 GPU-hours; plan for 4–10 h.
2. Check the run summary: each accepted budget beside October's, and any representative that climbed the ladder.
3. B1 fitting with `run_fossil_genus_family_rebuild.R fitting shared`, about 100 h.

## Critical files

- `R/02_Main_analyses/02_Model_calibration/01_run_model_calibration.R`
- `R/02_Main_analyses/02_Model_calibration/_components/01_build_sjsdm_cv_calibration_inventory.R`, `03_publish_sjsdm_cv_fit_budgets.R`
- `R/02_Main_analyses/03_Model_fitting/_components/01`–`09_*.R` (fitting-check wiring only)
- `R/Functions/Modelling/Cross_validation/`: the 7 new functions, each with a mirrored test in `R/03_Supplementary_analyses/Testing/testthat/Modelling/Cross_validation/`
- Reused unchanged:
  - `resolve_sjsdm_cv_calibration_budgets.R`
  - `validate_sjsdm_cv_production_calibration.R`
  - `validate_sjsdm_cv_calibration_evidence.R`
  - `select_sjsdm_cv_calibration_representatives.R`
  - `resolve_paleo_spatial_resolution_ids.R`
  - `run_main_analysis_stage.R`
- `R/03_Supplementary_analyses/One_time/Staged_rebuild/run_fossil_genus_family_rebuild.R` and `README.md`
- `R/02_Main_analyses/02_Model_calibration/README.md`; the rebuild plan
