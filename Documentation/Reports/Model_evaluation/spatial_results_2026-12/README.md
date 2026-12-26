# Fossil spatial results: record of the December 2026 build

This note records decisions about the fossil spatial results of 2026-12-18 that are not visible in the result files themselves. The results combine the genus and family models of the continental, regional and local units, refitted on VegVault 2.0.0 with the calibrated cross-validated workflow between 7 and 11 December 2026. Functional-type results are not part of this build (see below).

## Files

| File | Content |
| --- | --- |
| `Outputs/Tables/paleo_patterns_unit_2026-12-18.csv` | Variance partition, fitted and cross-validated performance, and model provenance per unit, resolution and component. |
| `Outputs/Tables/paleo_patterns_summary_2026-12-18.csv` | The same quantities summarised per scale, resolution and component. |
| `Outputs/Data/data_anova_results_2026-12-18__d9f26d42fec0e0fde9c24f7173bb8d6e__.qs` | The combined result object behind both tables. |

All three are written by `R/02_Main_analyses/04_Synthesis/_components/01_analyse_paleo_spatial_patterns.R`, run with `BIODYNAMICS_PALEO_RESOLUTION_IDS=genus,family`. The script only reads the model stores. Before the run, `R/03_Supplementary_analyses/Validation/Model_stores/Validate_model_stores.R` found no outdated target in any fossil spatial store beyond the rows of the model store freshness ledger.

## Files of 2026-12-25 replace the files above

On 2026-12-25 the three files were rebuilt as `Outputs/Tables/paleo_patterns_unit_2026-12-25.csv`, `Outputs/Tables/paleo_patterns_summary_2026-12-25.csv` and `Outputs/Data/data_anova_results_2026-12-25__1713041441a0a4082101c6fc21e0607f__.qs`. The units are the same. In the new files, 63 of the 68 models with a covariance penalty take their variance partition from a ridge refit (same penalty strength, `alpha_cov` 1 instead of 0.5; [#252]); the column `penalty_form` says which model a unit uses. The other five keep the half-lasso fit (`production_kept`) and are left out of the summary, which is computed per penalty form. The fitted and cross-validated performance of the ridge models is missing, because it was measured on the half-lasso fits; the files of 2026-12-18 still hold it.

The figures of 2026-12-26 in `Outputs/Figures/Spatial/` (`paleo_spatial_association_atlas`, `paleo_spatial_association_summary`, `paleo_variance_partitioning` and `paleo_variance_partitioning_predictor_inclusive`) show these files. They hold genus and family models only and keep models without a covariance penalty apart from ridge models, because the biotic share depends on the penalty.

## Units in the results

| Scale | Genus | Family |
| --- | --- | --- |
| Continental | 3 | 2 |
| Regional | 18 | 15 |
| Local | 62 | 57 |

Units without a row, counted from the target metadata of the stores on 2026-12-18:

- Units that stop at a data check (too few cores or sites, no abiotic variation, no positive spatial eigenvectors): 10 regional and 196 local units at each resolution. Their stores hold no built `mod_jsdm_<resolution>` target and only errors that `classify_sjsdm_unit_pipeline_error()` accepts as expected.
- 19 fitted models that are empty by design: the regularisation selection of these units marks the full model as infeasible (`selection_status = "full_model_infeasible"`), so the stored model and variance partition are `NULL` (target `data_sjsdm_regularization_selection_for_fit_<resolution>` in each store). These are Northern Asia continental family, 1 regional genus, 4 regional family, 4 local genus and 9 local family models.

## These files replace the genus and family rows of the October 2026 products

The 2026-12-18 tables replace the genus and family rows of the spatial products dated 2026-10-22 and earlier (`paleo_patterns_*_2026-10-22.csv`). The October rows came from fits on VegVault 1.0.0 before the relative-abundance threshold for vegetation plots ([#205]) and the region-appropriate projection of the spatial predictors ([#204]). They stay in `Outputs/` as a record and should not be used for the manuscript.

The functional-type models still date from September and October 2026. Their results wait for the rebuild of the functional-type groups ([#179]); until then the freshness ledger covers them, and the October functional-type rows are the latest available (except for the three units below, whose functional-type models must not be used).

## Outdated models removed from three North American local units

The local units am_r007_l004, am_r007_l006 and am_r011_l002 have five sites each. Under the North American projection their spatial eigenvector basis (`list_spatial_mev_core_basis`) has no positive eigenvectors, so the units cannot be fitted on current inputs. Their stores nevertheless held genus and family models built on an older basis: September 2026 models in am_r007_l004 and am_r007_l006, and models fitted on 9-11 December 2026 in am_r011_l002, where the pipeline (`error = "continue"`) used the cached October basis after the basis rebuild failed.

On 2026-12-18 Ondřej Mottl approved removing these models. The 10 genus and family model targets of each unit (models, evaluations and variance partitions) were deleted from the stores, so the units now count as units that cannot be fitted. The calibration unit inventory (`Documentation/Reports/Model_calibration/sjsdm_cv_fit_budget/calibration_unit_inventory.csv`) now lists am_r011_l002 as `expected_infeasible`, so a rerun of the local fitting skips it. The freshness check now reports any model built downstream of a target that currently fails (finding `built_on_failed_upstream`).

The functional-type models of the three units rest on the same failing basis. They stay in the stores until the functional-type groups are rebuilt, are covered by the functional-type rows of the freshness ledger, and must not be used. The calibration inventory still lists am_r011_l002 functional type as `prepared`: the functional-type rows of the inventory cannot be rebuilt before the functional-type preparation is rerun, and that rerun is expected to stop at the failing basis.

## An obsolete error record hid five fitted units

Five stores (local am_r010_l001, eu_r006_l007, eu_r008_l012 and eu_r009_l004, regional as_r002) held an error record from September 2026 for a target `data_community_taxa_classification_` that the current pipeline no longer defines. `load_spatial_model_results()` excludes a unit whose store holds an error in a target shared by all resolutions, so it dropped these units. With Ondřej Mottl's approval the record was removed from the five stores on 2026-12-18. This restored five models (am_r010_l001 and eu_r008_l012 at both resolutions, eu_r006_l007 genus); the other five models of these units are empty by design (see above).

## Comparison with the June 2026 results

Against the June 2026 results (`Outputs/Data/data_anova_results_2026-06-03__8fabce2ca345989bc421efc993f550d4__.qs`), no scale or resolution has fewer genus or family units. Three June models are absent: am_r007_l004 genus and family (see above) and eu_r009_l001 family, whose full model the regularisation selection now marks as infeasible. Thirteen local models are new.

<!-- Issue and pull-request links -->

[#179]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/179
[#204]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/204
[#205]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/205
[#252]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/252
