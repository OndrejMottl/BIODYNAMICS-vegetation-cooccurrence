# Model input corrections and rebuild plan

Issues: [#181], [#203], [#204], [#205], [#206], [#207], [#208] (all part of [#180]). Sequence (updated 1 Dec 2026):

1. **A** (merged in [#214]).
2. **V**: move to VegVault 2.0.0 and vaultkeepr 0.2.0 (merged in [#217], except the 2.0.0 trait analysis release, now in Stage B0).
3. **C**: relative-abundance threshold for vegetation plots (merged in [#221]).
4. **B**: the rebuild in four phases: B0 reviews and archive, B1 fossil genus and family, B2 traits and functional types, B3 modern.

A, V and C each started only after the previous stage was merged into `main`. The phases of B start as described in their sections.

## Decisions

- **Phased rebuild (1 Dec 2026).** Stage B runs fossil first instead of rebuilding everything at once, and the fossil analysis fits come before the modern stores; results that need modern models move to co-author Round 2 (Stage B, "GPU order after B1"). Since the [#218] fix ([#219]), the modern genus models are several times larger and are now the largest cost (Stage B, B3), while most results of the paper need fossil models only (`Documentation/Reports/Third_report/_Project_status_and_direction.qmd`). The modern models are needed for the nested-extent comparison, the fossil-modern comparison in the same grid cells and the continental functional-type comparison.
- **No further VegVault release (1 Dec 2026).** No VegVault release after 2.0.0 is expected while this paper is prepared, so the project stays on 2.0.0 and stores built in B1 are not extracted again later. The AlpinePlants_Austria leaf mass per area values (VegVault rule `try_sla_3117_mg_mm2`, 1,912 values, about 11 times too high; Stage V raw-queue evidence) are excluded in this project instead of waiting for a corrected rule.
- **Reviews (1 Dec 2026).** AI agents do the first round of the 2.0.0 trait review queues and of the 65 taxonomy rows added in Stage V; Ondřej approves the outcome as reviewer of record. Students check later. The methods disclose the AI round.
- **Before the rebuild (1 Dec 2026).** Keep a copy of the October stores. Recalibrate only the modern genus representatives if the calibration inventory allows it, otherwise keep the calibrated budgets and recalibrate only units that fail convergence. Drop the four functional-type trait sensitivity variants (the code stays; they are reachable only through `BIODYNAMICS_FT_TRAIT_VARIANT`). Keep `Data/Input/VegVault_1.0.0.sqlite` until the before/after comparison is done.
- **One full rebuild from a corrected VegVault (16-17 Nov 2026; replaced by the phased rebuild on 1 Dec 2026).** VegVault 1.0.0 stores `bio4` as 0 at age 0 for 94 % of gridpoints (south of 65.6 degrees N; [VegVault#78]) and has trait unit errors ([VegVault#76]). Both are corrected at the source, in a new VegVault release expected around 30 Nov 2026, not patched in this pipeline. The new release changes the extracted data of every store, so Stage B rebuilds everything once instead of rerunning selected targets. This also clears the [#178] drift of the spatial stores, every penalised partition ([#203]) and every American and Asian projection ([#204]) without separate reruns.
- **Ledger.** The freshness ledger stays in place for targets left outdated on purpose (for example the functional-type targets between B1 and B2), but after B3 it should be empty.
- **Projection ([#204]):** chosen per continent by measured distortion. Europe keeps EPSG:3035 exactly.
- **Plot filter ([#205]):** plots get their own relative-abundance threshold. Ondřej set it to 0.0025 from the Stage C diagnostics (merged in [#221]), so the 275 modern models are fitted once, with the new threshold, in B3.
- **The corrected release is VegVault 2.0.0 (25 Nov 2026).** It was published on 27 Nov 2026 (DOI in `Data/Input/README.md`) and comes with vaultkeepr 0.2.0. It is a major release, with a new schema, renumbered ids, trait units standardised at the source and corrected taxonomy, so it does not drop in under the old path. The new Stage V makes the repository changes it needs.
- **Traits (25 Nov 2026).** Retire the VegVault 1.0.0 trait corrections, regenerate the review queues on 2.0.0 and sort them automatically first; Ondřej decides only what the automated sorting cannot settle. The design that stops with an error on changed input stays.
- **Functional types (25 Nov 2026).** The functional-type part of Stage B (B2, and `ft_modern` in B3) waits for an adoption decision in [#179], so that the functional-type models are fitted once. [#202] is not added to the rebuild. The decision checkpoint is 4 Dec 2026 (decided 26 Nov 2026). If [#179] has no adoption decision by then, B2 uses the current hierarchical classification.
- **Fossil stores fixed after B1 (3 Dec 2026).** B1 is the only fit of the fossil genus and family models before submission, so nothing planned may make them outdated:
  - **Shared functions.** Until submission, the body of a function that a target of a fossil store calls is not changed; new behaviour goes into new functions. This applies to the code of [#182]-[#186], [#193], [#202] and [#209]. The partition definition frozen in [#209] is therefore applied downstream, in Stage 04, and not by editing the partition functions the temporal stores call (`aggregate_jsdm_variance_components()`, `compute_shapley_variance_components()` in `pipe_segment_model_summary_by_age.R`). The check is in Rules for every stage.
  - **Taxonomy.** The rows of `Data/Input/aux_classification_table.csv` that the fossil stores use stay as B1 used them until submission. The student check of the AI-reviewed rows (After Stage B) records any disagreement with rows that concern fossil pollen types, for example the two types assigned to genus *Ilex* on 1 Dec 2026, but does not apply it to the table before submission. Other rows may still change (for example names from the classified trait review): the table is a tracked file target in every store, so the fossil classification targets then rerun once, and nothing downstream refits as long as their output is unchanged.

## Rules for every stage

- Read `AGENTS.md` and the `.ai/` files it routes to before editing. All new names follow `Documentation/Implementation_inventories/R_architecture/r_naming_decisions_v1.md`.
- Run R with `rig run -r 4.5.1 ...` from the repository root. Do not run `renv::restore()`, `renv::snapshot()`, `sjSDM::install_sjSDM()` or pip/uv.
- No `git add`, commit, push or merge, and no issue or PR comments, unless Ondřej asks for that operation by name. Draft issue comments as text for him.
- **Invalidation hazard.** Every pipeline `tar_source()`s all of `R/Functions/` and there is no `tar_cue(depend = FALSE)`. Editing a shared function's body therefore invalidates every target that calls it, in every store. Downstream targets rerun only if the output hash changes. Never change the shape of `config_model_fitting` (passed whole to folds and fits) or `config_data_processing` (feeds the fossil interpolation). Never add locals to `build_jsdm_environment_formula()`: its formula stores the function environment, so new locals would invalidate `mod_jsdm` and all CV tuning in every paleo store.
- **Production stores.** Never run a production store's pipeline in stages A or C; use copies under `Data/Temp/`. Production stores are rebuilt only in Stage B, one phase at a time, after Ondřej's go-ahead for that phase.
- **Fossil stores after B1.** Every pull request merged before submission reports in its checks that `Validate_model_stores.R` finds no outdated target in the fossil stores apart from the rows of the freshness ledger (see Decisions, "Fossil stores fixed after B1").
- **Finishing a stage.** Run `generate_r_architecture_inventories.R`, `Document_functions.R`, `check_r_architecture.R`, `Generate_configuration.R` and `Check_configuration.R`. Then run the full suite with `R/03_Supplementary_analyses/Testing/Run_tests.R`. Report results, anything not verified, and the proposed commits.

## Stage A: code corrections ([#208], [#206], [#203], [#181], [#204])

Detailed implementation plan: [2026-11-16_stage_a_model_input_corrections.md](2026-11-16_stage_a_model_input_corrections.md).

**Status (17 Nov 2026):** implemented on branch `model-input-corrections`. Evidence and deviations are in `Documentation/Reports/Model_evaluation/stage_a_model_input_corrections_2026-11/`. Europe and America 0 ka still stop on the constant `bio4` predictor; the corrected VegVault release resolves this. The steps below are kept as the record of what Stage A set out to do.

**Start:** `rerun-project-docs` has been merged into `main`. Create branch `model-input-corrections` from `main` and work in the main checkout. Commit order (one commit per step): 1 to 6.

1. **[#208]: store-freshness validator and provenance.**
   - **Validator.** Add a workflow folder `R/03_Supplementary_analyses/Validation/Model_stores/`. Its README needs the 5 required headings and must be registered in `vec_workflow_readme_paths` in `check_r_architecture.R`. Put the functions under `R/Functions/Pipeline/Stores/`, with mirrored tests.
   - **Discovery and checking.** Find stores with `build_spatial_model_store_index()`, `resolve_pipeline_store_path()` and profile `target_store`. Use the `tar_outdated()` pattern from `validate_sjsdm_cv_preparation_freshness.R`.
   - **Ledger.** A CSV with columns: store, target pattern, reason, evidence, owner, expiry issue. The validator fails on any outdated target not covered by the ledger, and on stale ledger rows.
   - **Spatial provenance.** `load_spatial_model_results()` gains two columns: the final-model build date (`tar_meta` time of `mod_jsdm_selected_<res>`) and the partition build date.
   - **Temporal provenance.** In `04_analyse_paleo_temporal_patterns.R`, replace `model_anova_*` with `list_jsdm_variance_partition_*`. Add `cv_strategy`, `regularization_source`, `candidate_id` and both dates from `data_sjsdm_cv_model_provenance_timeslice_*`.
   - **Documentation.** Add the validator to `Documentation/Materials/main_analysis_workflow_guide.md` as a required check before republishing.
   - **Smoke check.** The validator flags the current temporal stores and passes on an up-to-date spatial store.
2. **[#206]: drop age terms for single-age input.**
   - In `build_jsdm_environment_formula.R:52`, extend the existing `is_age_present` expression with a single-age check (for example `dplyr::n_distinct(data[["age"]]) > 1L`). Add no new locals.
   - Set `use_age_in_formula: false` in the three profiles of `Configuration/Profiles/Main/Paleo/temporal.yml`.
   - Test: single-age input gives no age terms; the multi-age cases are unchanged.
3. **[#203]: carry the association penalty into the partition sub-models.**
   - First read `body(sjSDM:::anova.sjSDM)`, `body(sjSDM:::update.sjSDM)` and `str(mod$settings)` at runtime (sjSDM ships compiled R code).
   - Keep the name and pipe command of `compute_jsdm_variance_partition()`. Its body fits the same sub-models with `bioticStruct(diag, lambda = lambda_cov, alpha = alpha_cov)` and the model seed, and returns the same `sjSDManova` layout (`results`, `N`, `lls`, `species`).
   - Route `compute_jsdm_variance_partition_with_progress()` through the same routine and update its digest guard.
   - Tests: the sub-models receive `lambda` and `alpha`; with `lambda_cov = 0` the result matches `sjSDM:::anova.sjSDM()` within Monte Carlo tolerance.
   - Pilot on copies of about 5 penalised models across tiers: published versus new shares, the three-way fraction, and runtime. Draft the [#203] comment.
   - Add a `shortcut` pass-through to `run_pipeline()`.
4. **[#181]: temporal slice failures.**
   - **Slice window.** Add a new temporal-only key for the modelled-slice window: Europe 0–17500, America 0–19500, Asia 0–10500. Do not reuse `vegvault_data.age_lim`, which feeds the 8.5 h interpolation. Use the window in `pipeline_paleo_temporal.R:123-133` and `pipeline_sjsdm_tier_tuning.R:80-92`. Stage 04 labels slices outside the window `outside_window`.
   - **Cascade classification.** Extend the temporal cascade rules in `classify_sjsdm_unit_pipeline_error.R:137-167` to cover `data_spatial_mev_samples_*`, `data_spatial_scaled_list`, `data_model_input`, `mod_jsdm*` and `list_jsdm_variance_partition*` when the root cause is `insufficient_samples`. Leave the shared pipe segments untouched.
   - **Tuning with infeasible slices.** In `run_sjsdm_tuning_sequence.R:267-279`, accept `expected_infeasible` slices and tune only feasible ones. `load_sjsdm_tuning_summaries.R` skips them.
   - **Runner status.** Runners 07–09 write a status CSV, as `02_fit_paleo_spatial_regional.R` does.
   - **0 ka `ZeroDivisionError`.** Follow `.ai/debugging.md`. First rebuild Europe 0 ka on a store copy with the current code. If the error persists, write an MRE in `Data/Temp/debug_zero_division_timeslice_0.R` and test the candidate causes one at a time. Apply the minimal fix with a comment, plus a regression test.
5. **[#204]: region-appropriate projection.**
   - **Choose the projection.** Run a distortion script with the 9 Nov method on Albers equal-area (ESRI:102008 / 102025), and on Lambert azimuthal equal-area and azimuthal equidistant centred per continent. Pick the narrowest 5–95 % range and draft the [#204] comment.
   - **Configuration.** Add a per-continent CRS map in a key that `config_model_fitting` does not copy, with `europe: 3035`. Give each temporal profile a continent id. Leave `model_fitting.spatial_crs` unchanged and mark it superseded (removed at the full rerun).
   - **Resolver.** A new function resolves the CRS. Spatial units use `resolve_scale_id_from_store()` then `resolve_continent_ids_from_scale_ids()`; temporal units use the profile's continent id. It aborts when a continent has no entry.
   - **Projection target.** `data_coords_projected` uses the resolver. European output must stay byte-identical. `Predict_on_full_grid.R` also switches to the resolver.
   - **Configuration generator.**
     - Update the semantic reference `.rds`.
     - Add a rule after the fold-ladder check (`run_configuration_generation.R:908-927`): every `continent_id` in `spatial_grid.csv` has an entry, and no entry outside Europe is 3035.
     - Regenerate `config.yml`.
   - **MEM diagnostic.** Fix the R² < 0.99 threshold in the script before running it. For each North American and northern Asian unit (fossil and modern, all resolutions), regress the new MEMs on the stored MEMs and record the minimum R². Output the table and the refit list.
6. **Invalidation audit.**
   - Copy these stores to `Data/Temp/store_audit/`: Europe fossil continental and one local, one North American fossil local, one European modern, and one tier-tuning store.
   - Rebuild only `config_*`, `formula_jsdm_environment_*`, `data_sample_ids_checked*` and `data_coords_projected`, then run the step 1 validator.
   - Expected result:
     - European stores: only the partition targets outdated.
     - North American store: the coordinate chain plus the partition.
     - Tier-tuning store: unchanged.
   - Anything else: stop and report.

**Done:** all checks green, the CZ smoke run (`run_cz_pipelines.R`) passes, the audit matches expectations, and the pilot, distortion and MEM tables are drafted. PR relationships: Part of [#181], [#203], [#204], [#207], [#208]; Closes [#206].

## Stage V: VegVault 2.0.0 and vaultkeepr 0.2.0

Detailed implementation plan: [2026-11-25_vegvault_2_migration_plan.md](2026-11-25_vegvault_2_migration_plan.md).

**Status (1 Dec 2026):** merged in [#217] on 27 Nov 2026, without the 2.0.0 trait analysis release. The trait review and release (V3f steps 3-6) continue in Stage B0, with an AI first round instead of student review.

**Start:** A is merged. Ondřej has put the 2.0.0 database in `Data/Input/VegVault.sqlite` (the 1.0.0 file is kept as `Data/Input/VegVault_1.0.0.sqlite`) and has installed vaultkeepr 0.2.0 through renv. Stage V builds no production store.

1. Make the database version a `{targets}` dependency (`config_vegvault_release`), so that a database change outdates the extraction targets and the store validator reports it.
2. Confirm the extraction functions on vaultkeepr 0.2.0, and time the continental trait extraction.
3. Retire the 1.0.0 trait corrections into a version-specific folder and check that each 1.0.0 source rule is fixed at the source. Then sort the 2.0.0 review queues automatically, with Ondřej's decisions on the rest, and build the 2.0.0 trait analysis release.
4. Classify the new taxon names and VegVault's combined pollen types in the auxiliary table.
5. Compare 1.0.0 and 2.0.0 for the project windows. This includes the `bio4` and `bio12` checks that Stage B step 1 previously held, and the Asia 0 ka sample count.
6. Update the input and trait-correction documentation.

**Done:** all checks green; the CZ smoke run and the trait reference pipeline, through to the release, pass on 2.0.0; no 1.0.0 source rule remains unfixed; the comparison tables are drafted. PR relationships: Part of [#180].

## Stage C: relative-abundance threshold for vegetation plots ([#205])

**Status (1 Dec 2026):** merged in [#221] on 30 Nov 2026, with the threshold 0.0025 set by Ondřej. The refit of the modern models is Stage B3.

**Start:** V is merged, so the 2.0.0 database is in `Data/Input/VegVault.sqlite`; the diagnostics read its plot data. Work in a worktree or the main checkout; Stage C builds no production store. Stage C runs alongside [#179]. The modern viability check of [#179] uses the threshold Ondřej sets here.

1. **Relative abundance.** Add a modern-only target in `pipe_segment_community_prepare_modern.R` that converts each plot to relative abundance. Place it after colocated aggregation and before the Plantae filter, mirroring `prepare_community_proportions()` for pollen.
2. **Threshold key.** Add `minimal_relative_abundance_plots`, read by a modern-only config target and not added to `config_data_processing`.
   - `make_community_filter_targets()` gains an argument whose default reproduces the current fossil command text exactly.
   - The modern functional-type group-count selection uses the new threshold.
3. **Placement check.** `check_r_architecture.R:768-819` blocks new Community function files. Resolve this through the naming-decisions document, either with a ledgered exception or a rule change. Do not bypass it silently.
4. **Diagnostics.** Per continent, at 0.001, 0.0025, 0.005 and 0.01, report: records and plots removed, taxa lost after the core and sample filters, and matrix size. Stop there: Ondřej sets the value before Stage B starts.

**Done:** unit tests pass for cover and count sources, `tar_outdated()` on a fossil store copy shows nothing outdated by C's edits, and the diagnostics table is drafted for [#205]. PR relationships: Part of [#205].

## Stage B: phased rebuild and republication ([#207], and the rebuild parts of [#181], [#204], [#205], [#208])

**Status (1 Dec 2026).** The release check (former step 1) passed: VegVault 2.0.0 with the SHA-256 recorded in `Data/Input/README.md`, and vaultkeepr 0.2.0 at the `v0.2.0` tag (`cb215cf`), identical in `renv.lock`, the installed library and the `config_vegvault_release` target of the CZ trial stores. The decisions before the rebuild (former step 2) were taken on 1 Dec 2026 (see Decisions). No production store has been rebuilt yet.

Stage B runs in four phases. Each phase starts only after Ondřej's go-ahead for it, including whether it runs unattended. A phase that changes files works on its own branch and pull request.

| Phase | Content | Needs | GPU time |
| --- | --- | --- | --- |
| B0 | Reviews, archive copy, run set-up | nothing | none |
| B1 | Fossil genus and family, spatial (all tiers) and temporal | B0 steps 1, 2 and 5 | about 80-90 h |
| B2 | Trait release, functional-type classifications and models | B0 step 3, [#179] decision or 4 Dec 2026 | about 4 h fossil |
| B3 | Modern stores and the fossil-modern comparisons | B1, B2, fossil analysis fits | about 200 h or more |

**Every phase, before it starts:** the database file is unchanged (same SHA-256), and A, V and C are merged (done).

### B0: reviews, archive and run set-up (no production store)

1. **Archive.** Copy the production stores in `Data/targets/` to `Data/targets/_archive/2026-10_vegvault_1_0_0_stores/` and check file counts and sizes. They take about 36 GB (1 Dec 2026). The copy serves the before/after comparison of the published results. *Done 1 Dec 2026:* 16 stores, about 36 GB; file counts and sizes match the sources (robocopy listing), contents not hashed. `traits_reference` was already archived in Stage V.
2. **Taxonomy rows (before B1).** A fresh AI agent, which did not draft them, checks the 65 rows added to `Data/Input/aux_classification_table.csv` on 27 Nov 2026 against the review packet in `Outputs/Reports/Taxa_classification/`. Ondřej approves the result as reviewer of record. Corrections go into the table before B1, because the combined pollen types feed the fossil genus and family assignment. *Done 1 Dec 2026:* 56 rows agreed, 9 changed with Ondřej's approval (two fossil pollen types to genus *Ilex*, seven one-sample trait names to species); details in the README of `R/03_Supplementary_analyses/One_time/Data_migrations/VegVault_2_0_0/`. Student check pending. Further genus errors in the same trait source go to step 3.
3. **Trait review and release (alongside B1).** Follow V3f steps 3-6 of the Stage V plan, with an AI agent in place of the students for the first round:
   - the raw queue: the 47 drafted cases and the 4 held cases. *Done 2 Dec 2026:* after the exclusion rules below, the queue held 45 cases: 44 of the drafted cases, unchanged, and one new case reviewed by a single agent. The 3 other drafted cases and the 4 held cases left the queue, because the exclusion rules removed the datasets behind them. Ondřej approved the raw stage: 5,199 decisions, of which 7 manual exclusions (details in `Data/Input/Trait_corrections/README.md`);
   - names of the Midwestern and Southern US Herbaceous Species Trait Database that the automatic lookup placed by a wrong genus (found in step 2, for example `Eragrostis yuccifolium`, `Sporobolus flava`): check them and add auxiliary rows by the epithet reading, as approved for the seven names in step 2. *Done 2 Dec 2026, no rows added:* an independent AI review of the 20 drafted genus corrections rejected 13 (the seed mass and height fit the original genus) and was uncertain about 7; Ondřej decided to keep all 20 names at genus level. The 7 misspelt names go to the classified stage (details in `Data/Input/Trait_corrections/README.md`);
   - the AlpinePlants_Austria leaf mass per area values: exclude them. First check which existing step can do this, since the source-scale rule step has been empty since V3, and propose the mechanism to Ondřej before writing code. *Done 2 Dec 2026:* the source rules gained an `exclude` action with an optional dataset selector, as Ondřej approved; ten exclusion rules remove 2,592 records (these values and nine leaf-area datasets that hold leaf-size classes). Plant-height datasets with few distinct values are kept;
   - the classified sorting, an AI round on the classified queue, the classified approval, and the trait analysis release;
   - every approval record of a taxon decision names the AI round and "student check pending". The ten source exclusion rules did not come from an AI round: Ondřej approved them directly from the evidence tables they cite.
   This is the follow-up pull request announced in [#217].
4. **Evidence.** Save the modern compute estimate and the CZ timing comparison as an evidence README under `Documentation/Reports/Model_evaluation/`. *Done 1 Dec 2026:* `Documentation/Reports/Model_evaluation/modern_genus_refit_cost_2026-12/`, written by `R/03_Supplementary_analyses/One_time/Staged_rebuild/estimate_modern_genus_refit_cost.R`; about 206 GPU hours (121-363 h) for the modern genus units, against 34 h recorded in October.
5. **Run set-up for B1.**
   - The fossil spatial pipeline maps genus, family and functional type in every store (`pipeline_paleo_spatial_resolution.R`). B1 builds only the genus and family branches. *Implemented in [#223] (1 Dec 2026):*
     - the pipeline maps genus and family separately from functional type, so the genus and family branches no longer depend on the functional-type classification file or the trait store; target names are unchanged;
     - the six fossil spatial components (preparation and fitting, three tiers) read an optional `BIODYNAMICS_PALEO_RESOLUTION_IDS` (for example `genus,family`); with it they prepare and tune only those resolutions, tier tuning reads only their tuning results, and each unit requests every target except those only functional type or the trait store need (`select_pipeline_target_names_for_resolutions()`); without it nothing changes;
     - the one-time driver `R/03_Supplementary_analyses/One_time/Staged_rebuild/run_fossil_genus_family_rebuild.R` runs B1 steps 1 and 2 with the variable set for the spatial components only. *Extended 5 Dec 2026:* it also runs the scoped calibration of step 2 (`plan_scoped_calibration_2026-12-05.md`).
   - The local fossil component (`03_fit_paleo_spatial_local.R`, step 5) runs the common-regularisation sensitivity, which reads modern stores. B1 skips that step; it runs in B3. *Implemented in [#223]:* the component skips it whenever not all resolutions are selected.
   - Ledger rows for the functional-type targets left outdated on purpose until B2: the store validator matches rows to stores exactly, so they are written after B1 from the validator's output, with the B2 issue as expiry issue (moved to B1 step 3).
   - ~~Stage 02 (calibration) is not rerun, so the expected-infeasible units still come from the October calibration inventory (1.0.0 data).~~ *Corrected 5 Dec 2026:* after B1 preparation, all eight fossil genus and family calibration representatives held evidence for different inputs (`incompatible_inputs`), so the Stage 03 check would stop fitting. Stage 02 is therefore rerun for the groups `paleo_spatial_genus`, `paleo_spatial_family` and `paleo_temporal_genus` only (B1 step 2; `Documentation/Implementation_plans/plan_scoped_calibration_2026-12-05.md`). Their inventory, including the expected-infeasible units, is rebuilt from the 2.0.0 stores; the functional-type and modern groups keep the October inventory and budgets until B2 and B3. B1 step 3 still checks that no unit was skipped wrongly or failed.

**Done:** the archive copy is checked, the taxonomy rows are approved, and Ondřej has agreed the B1 run method.

### B1: fossil genus and family

Steps 1 and 2 run with `run_fossil_genus_family_rebuild.R` ([#223]; calibration added 5 Dec 2026).

1. Stage 01 preparation, components 01-03 (fossil spatial) and 07-09 (temporal). The continental fossil extraction takes hours.
2. Stage 02 calibration of the groups `paleo_spatial_genus`, `paleo_spatial_family` and `paleo_temporal_genus` (eight representatives; the earlier incompatible evidence is archived automatically), then Stage 03 fitting, components 01-03 (tier tuning, then genus and family per unit) and 07-09 (temporal genus), with the newly published budgets.
3. **Checks.**
   - `Validate_model_stores.R` on every fossil store; record the outdated functional-type targets in the freshness ledger, then it passes with only those rows.
   - No unit failed or was skipped because its 2.0.0 data differ from the calibration inventory.
   - Europe and America 0 ka are fitted. Asia 0 ka stays excluded (one sample in 2.0.0).
   - Stage 04 shows no `unexpected_error` slice.
4. **Republish the fossil results.** Stage 04 components 01 (fossil spatial) and 04 (temporal); temporal network metrics and residual association matrices; temporal similarity and half-life with the [#183] engine. These results are needed before [#182]-[#186] and [#207], and for the methods meeting (week of 14 Dec 2026).

**Compute.** About 4 GPU-hours for the calibration at October data sizes (plan for 4-10 h; `plan_scoped_calibration_2026-12-05.md`), about 59 h recorded for the fossil spatial genus and family units and about 19 h for the temporal stores (`refit_cost_by_unit.csv`; temporal `tar_meta`), plus about 6-10 h for the penalised partitions ([#203]). Another project also uses the GPU, so this can take longer.

### B2: traits and functional types

**Start:** the trait analysis release is built (B0 step 3), and [#179] has an adoption decision or 4 Dec 2026 has passed.

1. Run the trait reference pipeline into the production store `Data/targets/traits_reference/` (the 1.0.0 store is archived).
2. Build the fossil continental functional-type classifications, then the functional-type branches of every fossil spatial store (about 4 h recorded).
3. Remove the B2 ledger rows from the store validator.

### B3: modern stores and fossil-modern comparisons

**Start:** B1, B2 and the fossil analysis fits of [#184], [#193] and [#202] are finished (see the GPU order below).

1. **GPU test.** Fit one copy of the Europe continental modern genus model (19,634 plots and about 881 genera after the [#218] fix and the plot threshold) and record GPU memory and time. Stop and report if it does not fit in memory.
2. **Calibration.** Recalibrate the modern genus representatives in Stage 02 if the calibration inventory allows it; otherwise keep the budgets and recalibrate only units that fail convergence. Calibration takes 1-2 days.
3. **Rebuild.** Stage 01 components 04-06, then Stage 03 components 04-06. Run regional and local before continental, and Europe continental last.
4. **Sensitivity and synthesis.** Run the common-regularisation sensitivity, Stage 04 components 02 and 03, and the Stage 05 tables.
5. **Checks.** `Validate_model_stores.R` passes on every store with an empty ledger; `bio4` varies continuously in the modern European and Asian stores.

**Compute.** The modern genus models grew with the [#218] fix: in the CZ trial store, 91 genera became 471 and the genus fit time grew tenfold. Scaled to the published modern genus units, this gives about 207 h (121-364 h) instead of the 34 h recorded, about 106 h of it for Europe continental. Family, `ft_modern`, tier tuning and the calibration come on top.

### GPU order after B1 (decided 1 Dec 2026)

After B1 the GPU runs, in this order: B2 (about 4 h), the fossil analysis fits that their issues plan before 31 Dec 2026 (the replicate and subset fits of [#184], about 95 fits; the component removal of [#193]; the family temporal fits of [#202]), then B3. The structure part and its four checks are therefore complete for Round 1 (11 Jan 2027). The results that need modern models ([#187], [#189], [#205], [#210]) move to Round 2 (15 Feb 2027), and the Round 1 skeleton ([#198]) shows the fossil results only. This also puts the largest untested model, Europe continental modern genus, last.

### After Stage B

- Students check the AI-reviewed taxonomy rows and trait decisions. A changed row reruns only the targets whose output changes; the auxiliary table is a tracked file target in every store. Rows that concern fossil pollen types are not changed before submission (see Decisions, "Fossil stores fixed after B1").
- Correct the calibration statements in `Documentation/Reports/Third_report/_Project_status_and_direction.qmd`.
- Add a dated publication-products README for each republication, next to `publication_products_2026-10-22/`, with the VegVault version, DOI and vaultkeepr version.
- Delete `Data/Input/VegVault_1.0.0.sqlite` once the published and rebuilt results have been compared (Ondřej).
- The methods disclose the AI first round of the trait and taxonomy reviews.

**Done:** the validator passes with an empty ledger on every store, and every published table has provenance columns and build dates. PR relationships: B1 closes [#181]; [#207] closes once its last item, the corrected calibration statements (After Stage B), is done; B3 closes [#204], [#205] and [#208].

### Issue updates (1 Dec 2026)

Done on Ondřej's request:

- [#180]: new section "Order of the refits" in the umbrella issue.
- [#198]: the Round 1 skeleton shows the fossil-pollen results; [#187], [#189] and [#205] removed from its relationships, [#204] and [#210] limited to their fossil-pollen parts.
- [#187], [#189], [#205], [#210]: moved to the Round 2 milestone, with a comment each.
- [#205]: the rule, conversion, diagnostics and test items are ticked (all done in [#221]).
- [#181], [#204], [#207]: comments replacing "the full rebuild from the corrected VegVault release" with the part that refits them.

Not changed: [#179] still mentions the Round 0 briefing; [#184], [#193] and [#202] already plan their fits before 31 Dec 2026.

<!-- Issue and pull-request links -->

[#178]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/pull/178
[#179]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/179
[#180]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/180
[#181]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/181
[#182]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/182
[#183]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/183
[#184]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/184
[#186]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/186
[#187]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/187
[#189]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/189
[#193]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/193
[#198]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/198
[#202]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/202
[#203]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/203
[#204]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/204
[#205]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/205
[#206]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/206
[#207]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/207
[#208]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/208
[#209]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/209
[#210]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/210
[#214]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/pull/214
[#217]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/pull/217
[#218]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/218
[#219]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/pull/219
[#221]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/pull/221
[#223]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/pull/223
[VegVault#76]: https://github.com/OndrejMottl/VegVault/issues/76
[VegVault#78]: https://github.com/OndrejMottl/VegVault/issues/78
