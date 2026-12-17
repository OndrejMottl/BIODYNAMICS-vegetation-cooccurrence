# Plan: classify fossil temporal slices by data coverage and fit every slice that can support a model

Status: approved by Ondřej on 13 Dec 2026. Base: `main` at 83eef112. Work in a new worktree; runs only with Ondřej's go-ahead.

## Decisions (Ondřej, 13 Dec 2026)

1. **Categories:** CV route plus size.
   - Good and excellent need the slice's own CV.
   - Excellent also needs ≥ 200 sites and ≥ 20 informative taxa.
   - Low means a model without its own CV.
   - Not possible means no model.
2. **Taxon rule:** for slices that fail the current rule only, a taxon counts as informative when present at ≥ 5 sites. The 71 existing fits are unchanged.
3. **Asia regularisation:** borrowed from America's pooled CV choice, recorded as `borrowed_tier`.
4. **Asia 0 ka:** re-included as a candidate slice.

## Context

The temporal fitting finished on 13 Dec. It produced 71 models: 33 for Europe, 38 for America and none for Asia. Another 26 slices produced no model:

- **Europe:** 16500–17500 (3 slices).
- **America:** 19000 and 19500 (2 slices).
- **Asia:** all 21 slices.
  - 20 slices are `full_model_infeasible`.
  - 6500 is `tier_pooled_regularization_required`, but Asia has no pooled regularisation of its own, so it stops with "Tier-pooled feasibility requires one complete tier artifact".

The limiting factor is the rule for which taxa count as informative, not the number of sites. A taxon counts only if it has at least 10 presences (`min_n_samples`) at 5 or more sites (`min_n_cores`). A model needs at least 5 informative taxa (`min_n_taxa`). Asia slices have 14–23 sites and 9 genera, and only 2–5 genera pass that rule.

The value 10 does two jobs: it is the minimum number of training samples and the minimum number of presences per taxon.

The diagnostics table is `Documentation/Reports/Model_evaluation/temporal_slice_coverage_2026-12/temporal_slice_coverage_diagnostics.csv`, written by `R/03_Supplementary_analyses/Diagnostics/Pipelines/Temporal/Paleo/diagnose_temporal_slice_coverage.R` (first made on 13 Dec in a temporary script; the kept script reproduces it exactly on 15 Dec). If a taxon only has to be present at 5 or more sites, 23 of the 26 slices reach 5 or more informative taxa:

- Europe: 6–8 informative taxa in the 3 slices.
- America: 7–8 in the 2 slices.
- Asia: 18 slices reach 5–6. Asia 500, 1000 and 6000 stay at 4.

Ondřej's decision (13 Dec): classify the slices as not possible, low, good or excellent data coverage, so that as many slices as possible get a model and every result carries its category.

Constraints:

- **Fossil freeze** (3 Dec). Until submission:
  - no edit to the body of any function a fossil store target calls;
  - the 71 existing fits must stay valid;
  - `Validate_model_stores.R` must show no outdated fossil target beyond the rows of the freshness register (`model_store_freshness_ledger.csv`).
- **Thresholds are Ondřej's.** This plan prepares the diagnostics and gives a recommended value for each threshold.

## Approach

The approach has two parts.

**First part: new models.** Fit every slice that the current rule rejects but a relaxed taxon rule accepts. These go in new targets inside the existing temporal stores, so no existing target changes.

**Second part: one category per slice.** It is assigned in Stage 04 synthesis from thresholds in the configuration. It is carried into the synthesis tables and the trajectory figure. Changing a threshold later reruns only Stage 04.

### Coverage categories (recommended rule; values in configuration)

| Category | Rule | Slices (from diagnostics) |
| --- | --- | --- |
| excellent | own CV, ≥ 200 sites and ≥ 20 informative taxa | 43 (Europe 19, America 24) |
| good | own CV, below the excellent thresholds | 26 (Europe 14, America 12) |
| low | model fitted without own CV: regularisation pooled from the region's other slices (America 0, 18000), relaxed taxon rule, or regularisation borrowed from another region | 25 (America 2 + 23 new fits) |
| not possible | no model even under the relaxed rule | 3 (Asia 500, 1000, 6000) |

- "Informative taxa" in the excellent threshold uses the current rule, which the CV also uses.
- Each slice also records the descriptors behind its category: `n_sites`, `n_samples`, `n_taxa`, informative taxa under both rules, `cv_feasibility_status`, `regularization_source` and `model_source` (`main`, `low_coverage` or `none`).

### New models (low-coverage fits)

**1. Configuration.** Add a new block `temporal_slices.coverage` in `Configuration/Profiles/Main/Paleo/temporal.yml`, with the keys below.

| Key | Europe / America | Asia |
| --- | --- | --- |
| `low_coverage_min_taxon_samples` | 5 (relaxed per-taxon presence threshold; the site threshold stays `min_n_cores`) | 5 |
| `low_coverage_regularization_donor_profile` | `~` (use the region's own pooled CV) | `project_paleo_temporal_america` (its `target_store` and `tier_id` are read from that profile) |

- The category thresholds also go in this block: `excellent_min_locations: 200` and `excellent_min_informative_taxa: 20`.
- No existing `config_*` target reads `temporal_slices`, and `load_temporal_slice_ages()` ignores extra keys. So the new block invalidates no existing target.
- Declare the change in `configuration_reference_changes.csv`: 3 main profiles plus the 3 inherited `issue_138` profiles. Then run `Update_configuration_reference.R`, `Generate_configuration.R` and `Check_configuration.R`.

**2. New per-slice segment** `R/Pipelines/_pipes/pipe_segment_model_low_coverage.R`. It is added to `targets_per_age_slice` in `R/Pipelines/pipeline_paleo_temporal.R` only. The global target `config_temporal_slice_coverage` (always rerun; reads the new block with `load_active_config_value()`) sits in its own segment, `pipe_segment_config_temporal_slice_coverage.R`. The per-slice targets:
- `data_low_coverage_partition_diagnostics`: an unchanged call to `diagnose_cross_validation_partitions()`.
  - Arguments: `cv_strategy = "none"`, empty assignments, `min_taxon_samples` from the new key.
  - Gives one row for the full model.
- `data_low_coverage_feasibility`: an unchanged call to `resolve_cross_validation_strategy()`, with the same training thresholds as the main targets.
- `data_low_coverage_tier_regularization_artifact`: always rerun; an unchanged call to `load_sjsdm_tier_tuning_artifact()` on the region's own tier store.
- `data_low_coverage_donor_tier_regularization_artifact`: always rerun; new function `load_sjsdm_donor_tier_tuning_artifact()` reads the donor profile's tier store with the donor `tier_id`, or returns an empty selection when no donor is configured. That is Asia, using America.
- `data_low_coverage_regularization_selection`: new function `resolve_sjsdm_low_coverage_regularization()`. It returns one row in the same shape as `resolve_sjsdm_regularization_for_fit()`. The slice gets a low-coverage fit only when both hold:
  - the main route gives no model: `full_model_infeasible`, or tier-pooled without an artifact of its own;
  - the relaxed rule makes the full model feasible.

  It records `regularization_source` (`tier_pooled` or `borrowed_tier`), `source_tier`, `candidate_id` and the reason for the decision.
- `mod_low_coverage_jsdm`: the same `fit_jsdm_model()` arguments as `mod_jsdm` (`pipe_segment_model_fit.R:68-113`), including `invisible(config_sjsdm_cv_fitting)` and the same fit budget. It is NULL unless the selection says to fit.
- Follow-on targets, all calling existing functions: `mod_low_coverage_jsdm_selected` (`compute_jsdm_se()`), `list_low_coverage_jsdm_evaluation_fitted` (`evaluate_jsdm()`, which includes the convergence diagnostics), `list_low_coverage_jsdm_variance_partition` (`compute_jsdm_variance_partition()`) and `data_low_coverage_model_provenance` (`summarise_sjsdm_model_provenance()`).
- `data_temporal_slice_coverage`: one row of coverage descriptors per slice, built by the new function `summarise_temporal_slice_coverage()` from the main and low-coverage feasibility tables and the low-coverage selection.

**3. New combine segment** `pipe_segment_model_low_coverage_by_age.R`, added after `targets_models_by_age` is built. It produces:

- `list_low_coverage_jsdm_variance_partition_by_age`;
- `data_low_coverage_anova_components_by_age`, via `aggregate_jsdm_variance_components()`, which drops NULL slices;
- `data_temporal_slice_coverage_by_age`: the per-slice coverage descriptors bound into one table.

**Network metrics.** These are computed from `data_model_input` for every slice, so they already exist for the new slices.

**4. Asia 6500.** Its main targets keep stopping with the tier error. Fixing that inside `resolve_sjsdm_regularization_for_fit()` would change all six pipelines, so the low-coverage route fits this slice instead. The runner and the status check treat the slice as covered.

**5. Asia 0 ka.**

- Remove `excluded_ages: !expr c(0)` and its outdated comment from the Asia profile.
- Declare the change in `configuration_reference_changes.csv`: the Asia main profile plus its inherited `issue_138` profile.
- This adds one `tar_map` branch to the Asia store only. Asia's combine targets become outdated and are rebuilt. Asia has no fitted models, so no existing result changes.
- The slice goes through the same main route and low-coverage route as the others.
- The Europe and America stores are untouched.

### Status check and runners

- Fix `classify_sjsdm_timeslice_status()`. No store target calls it, so the freeze does not apply.
  - Keep only metadata rows whose names are in the current `tar_manifest()`. This removes the false `unexpected_error` at 0 ka for Europe and America, which comes from the retired `model_jsdm_timeslice_0`.
  - Report a built but NULL model as `no_model`, not `ok`.
  - Add a `model_source` column: `main`, `low_coverage` or `none`.
  - Treat a main-route error as expected when a low-coverage model covers the slice.
- Fitting runners 07–09:
  - abort only when a slice has neither a main nor a low-coverage model and the relaxed rule says it should have one;
  - write the coverage table with the slice-status CSV.
- With these changes, `tar_prune()` of the outdated June rows is no longer needed for a clean status.

### Stage 04 and figures

- New function `classify_temporal_slice_coverage()`. It applies the thresholds from the configuration to `data_temporal_slice_coverage_by_age` and returns `coverage_category`.
- `R/02_Main_analyses/04_Synthesis/_components/04_analyse_paleo_temporal_patterns.R`:
  - Bind the low-coverage variance components to the main ones and add a `model_source` column. Today the main components are read at :99-125.
  - Join `coverage_category` into the unit table (today :153-190, where `availability_status` is hard-coded "available") and into the density table (:212-460).
  - Build the slice list from `load_temporal_slice_ages(flag_modelled_only = FALSE)` instead of from store metadata, which still includes outdated slices.
- `load_paleo_temporal_slice_provenance()` also reads the low-coverage provenance (new argument `model_route`). It is a Stage 04 reader, not a store target, so it may change.
- `R/02_Main_analyses/05_Visualisation/_components/07_plot_paleo_temporal_trajectories.R`:
  - add `coverage_category` to the `distinct()` calls (:138-145, :176-182);
  - draw low coverage as hollow points with a dashed line;
  - leave not possible as gaps.

## Implementation notes (13 Dec 2026)

Where the implementation on branch `coverage-categories` departs from the plan above, or adds to it:

- **Empty upstream data.** Every low-coverage target returns `NULL` when the slice's data stop upstream (for example too few samples), so the new segment adds no errors of its own. Such a slice has no coverage row; Stage 04 takes its status from its upstream errors and labels it `not_possible` when that status is `expected_infeasible`.
- **Main-route percentage table.** When no slice of a store has a main-route model (Asia), `data_anova_components_by_age_percentage` cannot be built. `classify_sjsdm_timeslice_status()` reports this shared error as `no_model` with reason `no_main_route_models`.
- **Runner abort rule.** The runners abort on `unexpected_error` or `not_built` in the per-slice table, which classifies every errored target of the current pipeline. The pipeline condition alone stops a run only when the coverage table could not be read, because the Asia 6500 main-route error recurs on every run by design.
- **Density table slice list.** Kept from store metadata (it carries the `outside_window` rows from [#181]) rather than switched to `load_temporal_slice_ages()`. Since the third review (15 Dec 2026), Stage 04 passes the current target names from `tar_manifest()` to the status check, as the runners do.
- **Figure.** The coverage legend uses the labels "Good or excellent" and "Low" to fit one row. Network modularity is data-based and exists for every slice; slices with category `not_possible` are drawn as gaps in both panels. The figure stops with a message when a slice with a result has no coverage category (stores built before the low-coverage targets).
- **Freshness register.** Besides the temporary rows for unbuilt targets, one lasting row covers the Asia 6500 main-route errors and the Asia percentage table, which remain by design after the build. It expires with [#232], the post-submission issue on Asia's own pooled regularisation.
- **Asia 0 ka.** The store still holds the errors of the 16 Nov 2026 build, which found 1 sample at 0 ka (10 required). A count of 13 sites at 0 ka on VegVault 2.0.0 was noted on 13 Dec, but it cannot be traced to a saved diagnostic table (the 13 Dec table has no Asia 0 ka row), so the sample count is unverified until the build. If the slice has fewer than 10 samples, its targets stop upstream and Stage 04 labels it `not_possible`.
- **Threshold changes stay in Stage 04 (14 Dec 2026, after review).** The store target `config_temporal_slice_coverage` keeps only `low_coverage_min_taxon_samples` and `low_coverage_regularization_donor_profile`; Stage 04 reads the category thresholds from the configuration directly. Changing a category threshold therefore leaves the model stores current.
- **Low-coverage fit function (14 Dec 2026, after review).** `mod_low_coverage_jsdm` calls the new function `fit_low_coverage_jsdm_model()`, which holds the selection check and the same `fit_jsdm_model()` settings as `mod_jsdm`, instead of a multi-statement target command. Its seed and device come from the `cross_validation` settings (`fit_seed` 900723, `fit_device` GPU), the values `mod_jsdm` uses.
- **Category of slices without a model (14 Dec 2026, after review).** The category follows feasibility. Stage 04 marks a slice `not_possible` when its model is not available (for example a fit that failed), in the density table and in the published coverage table.
- **Slices that stop upstream (15 Dec 2026, after the second review).** A slice whose data stop before the coverage descriptors still builds its terminal targets, holding `NULL` without an error. Stage 04 therefore takes the status of a slice without a coverage row from its upstream errors, not from the terminal target, and adds such slices to the published coverage table (model source `none`). The unit table takes its category from the density table, so the three tables agree, and the figure leaves a `not_possible` slice as a gap in both panels.
- **Convergence of the low-coverage fits (15 Dec 2026).** `diagnose_temporal_continents.R` reads the low-coverage evaluation of every slice without a main-route model and reports `model_source` beside the convergence values.
- **Methods text (15 Dec 2026).** The temporal-axis paragraph of `Documentation/Manuscript/sections/03_methods.qmd` describes the coverage routes and categories, with values read from the configuration. After the third review it also states the region-wide taxon filters (at least `min_n_cores` cores and `min_n_samples` site–age combinations across all ages of a region's records, applied before slicing), which decide which taxa enter the models; the per-slice informative-taxon rule decides only whether and how a slice is modelled.
- **Third review (15 Dec 2026).**
  - *Tuning step.* When a tuning round stops on an expected infeasibility, `run_sjsdm_tuning_sequence()` classifies only the errors recorded during that round, so old errors in the store (for example of retired targets at Asia 0 ka) no longer stop the Asia runner.
  - *Stage 04 status.* Stage 04 filters the store metadata to the current targets before classifying slices. The per-slice availability and category rules moved into the new tested function `resolve_temporal_slice_availability()`, whose test includes a slice with errors of a retired target.
  - *Covered errors.* For a slice with a low-coverage model, only errors of the main fitting chain (cross-validation, regularisation selection and `mod_jsdm*` targets) count as covered; an error in its data or network-metric targets is still reported.
  - *Donor profile.* `load_sjsdm_donor_tier_tuning_artifact()` checks its configuration file and reader and stops with a clear message when the donor profile lacks `target_store` or the tier identifier.
- **Fourth review (15 Dec 2026).**
  - *Failed main-route fits.* A slice whose pipeline status is not `ok` takes that status in Stage 04 for every model route, not only for slices without a coverage row, so a failed `mod_jsdm` (built as `NULL` without an error on its terminal target) is no longer published as available and its category becomes `not_possible`. Judging only current targets makes this safe. On the current stores this changes one row: Asia 6500, which has no model until its low-coverage fit is built, is now `unexpected_error` instead of available.
  - *Form.* `resolve_temporal_slice_availability()` applies its rules with vectorised `dplyr::case_when()` calls instead of a per-row anonymous function, and has an example.

## Work order

1. **Worktree** `coverage-categories`. Copy this plan to `Documentation/Implementation_plans/plan_temporal_slice_coverage_categories_2026-12-13.md`.
2. **Configuration block.** Add it, declare the reference change, regenerate, then run `Check_configuration.R`.
3. **Each new function, test first** (`.ai/r-functions.md`): roxygen stub, then failing tests, then the implementation, then `Run_tests.R`.
   - The new functions are `resolve_sjsdm_low_coverage_regularization()`, `summarise_temporal_slice_coverage()` and `classify_temporal_slice_coverage()`.
   - Then fix `classify_sjsdm_timeslice_status()` and its test.
   - Inline anonymous stubs only.
4. **Segments.** Add the two segments and wire them into `pipeline_paleo_temporal.R`. Check that the manifest lists the new targets and that every existing target's command is unchanged.
5. **Runners and Stage 04.** Change the runners, Stage 04 and the figure script, and update the affected tests:
   - `test-classify_sjsdm_timeslice_status.R`
   - `test-load_paleo_temporal_slice_provenance.R`
   - `test-issue176-predictor-inclusive-workflow-contract.R`
   - `test-main-analysis-manuscript-visualisation-contract.R`
6. **Inventories and documentation.**
   - Inventory rows, then `generate_r_architecture_inventories.R`, `generate_persisted_contract_manifest_inventory.R` and `check_r_architecture.R`.
   - `Document_functions.R`, then the Quarto render for the function pages.
7. **Register rows.** Add temporary freshness-register rows for the targets that cannot be current until the build:
   - the low-coverage targets in the three temporal stores (`missing_metadata`);
   - the Asia 0 ka branch and the Asia combine targets (`outdated`).
8. **Draft PR (code)**, then an independent review with `/pr-review`.
9. **After merge** (Ondřej's go-ahead): build the low-coverage targets.
   - Run the fitting runners in the order Europe, America, Asia, so that Asia's donor artifact already exists.
   - Before the Asia build, `tar_prune()` the Asia store (with Ondřej's go-ahead). It removes only the targets retired in June 2026, whose old errors would otherwise remain in the metadata; Asia has no fitted model to lose. Check the Asia 0 ka sample count in the same step.
   - Time the 3 Europe fits before starting the rest. The slices are small (13–23 sites), so each fit should take minutes, not hours; this is not yet measured.
10. **Record PR.**
    - Remove the temporary register rows.
    - Run Stage 04 and the trajectory figure.
    - Commit the coverage table, the evidence and the progress pages.

## Verification

- `Run_tests.R`: all tests pass, including the new ones.
- `check_r_architecture.R`: 0 findings.
- `Check_configuration.R`: exit 0. 26 profiles equal to the v1 reference after the declared change.
- **Before the build:**
  - `tar_outdated()` on the Europe and America stores lists only the new low-coverage targets;
  - `tar_outdated()` on the Asia store lists those plus the 0 ka branch and the Asia combine targets;
  - `Validate_model_stores.R` shows only the `missing_metadata` rows listed in the freshness register;
  - every existing `mod_jsdm_timeslice_*` keeps its hash.
- **After the build:**
  - `Validate_model_stores.R` passes with only the lasting Asia 6500 register row (expiry [#232]);
  - every low-coverage fit converged (`list_convergence_diagnostics`: slope < 0.01, median diff < 1), checked with `diagnose_temporal_continents.R`;
  - the coverage table has 97 rows (98 if Asia 0 ka returns), and the category counts match the diagnostics table;
  - the runners' status CSVs contain no `unexpected_error`.

## Critical files

- `R/Pipelines/pipeline_paleo_temporal.R` (insertion points :105, :138, after :162, :179-180)
- `R/Pipelines/_pipes/pipe_segment_model_fit.R` (pattern to copy, unchanged)
- `R/Pipelines/_pipes/pipe_segment_model_cross_validation.R:233-281` (pattern to copy, unchanged)
- `R/Functions/Modelling/Cross_validation/resolve_sjsdm_regularization_for_fit.R`: output shape to match, unchanged.
- `R/Functions/Modelling/Cross_validation/load_sjsdm_tier_tuning_artifact.R` (reused, unchanged)
- `R/Functions/Modelling/Cross_validation/classify_sjsdm_timeslice_status.R` (fixed)
- `R/02_Main_analyses/03_Model_fitting/_components/0{7,8,9}_fit_paleo_temporal_*.R`
- `R/02_Main_analyses/04_Synthesis/_components/04_analyse_paleo_temporal_patterns.R`
- `R/02_Main_analyses/05_Visualisation/_components/07_plot_paleo_temporal_trajectories.R`
- `Configuration/Profiles/Main/Paleo/temporal.yml`, `Documentation/Implementation_inventories/Configuration/configuration_reference_changes.csv`
- `Documentation/Implementation_inventories/Model_stores/model_store_freshness_ledger.csv`

## Later (after submission)

- Apply the same categories to the spatial units.
- Decide whether every slice should use the decoupled per-taxon threshold. Doing so means refitting the 71 models, about 26 h.
- Extend the Asia window beyond 10500 if the coverage allows it.

## Disclosure

Claude proposed the category rule, the relaxed taxon threshold and the borrowed-regularisation design from Ondřej's request. The thresholds and the borrowing are methodological choices for Ondřej. The methods text must state:

- the category rule;
- the relaxed taxon rule;
- that Asia's regularisation is borrowed from America.

Claude drafted that methods text on 15 Dec 2026; it is for Ondřej to check and to disclose as an AI contribution.

[#181]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/181
[#232]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/232
