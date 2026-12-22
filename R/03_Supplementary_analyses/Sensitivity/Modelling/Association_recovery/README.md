# Recovery of covariance-penalised association matrices

## Purpose and backstory

About half of the fitted fossil-pollen models have a covariance penalty (`lambda_cov` = 0.1) chosen by cross-validation, and their residual association matrices are nearly empty ([#238]). The reproducibility ceiling of two such slices was 0.20 and 0.09 ([#184]). Production cross-validation stays unchanged (decision of 20 Dec 2026). This workflow tests whether these models can be recovered for the association analyses ([#248]): it refits them in a separate store under two variants and measures the ceiling of each with the code of [#184].

| Variant | `lambda_cov` | `alpha_cov` | Meaning |
| --- | --- | --- | --- |
| `no_penalty` | 0 | 0.5 | No covariance penalty (`alpha_cov` is inactive at 0). |
| `ridge` | 0.1 | 1 | The production strength as a pure L2 penalty. |

In `{sjSDM}`, `alpha_cov` = 1 is pure ridge and 0 is pure lasso (`bioticStruct()` sets `l1 = (1 - alpha) * lambda` and `l2 = alpha * lambda`). The production setting (0.1, 0.5) is therefore half lasso, and the `ridge` variant tests whether the lasso part empties the matrices. Every other setting (data, coefficient and spatial penalties, fitting budget) is that of production.

The models are derived from the pinned association records of [#182]: fitted genus models with `lambda_cov` > 0 and at least 10 taxa, the smallest matrix any comparison accepts. That gives 25 temporal slices (Europe 9, North America 16; the Northern Asian slices have 7–8 taxa), 9 regional and 20 local units. Each model and variant is fitted with 10 replicate seeds for the ceiling and with the production seed. The production-seed refit is the matrix that represents the model in the what-if analyses. Two pass-through controls are refitted with the production regularisation and seed, and must reproduce the stored matrix exactly.

## Status and entry point

Status: active sensitivity workflow for the January 2027 methods meeting.

Supported entry points:

- `run_association_recovery.R` runs the refits, with the stage as its argument:
  - `manifest` (default) fits nothing;
  - `smoke` runs one European slice and one local unit;
  - `temporal`, `regional` and `full` run the stages cumulatively in one store.
- `analyse_association_recovery.R` writes the tables and figures, with the profile as its argument.

Run from the repository root with the pinned R, one GPU stage at a time:

```powershell
rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/Association_recovery/run_association_recovery.R smoke
rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/Association_recovery/run_association_recovery.R temporal
rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/Association_recovery/run_association_recovery.R regional
rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/Association_recovery/run_association_recovery.R full
rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/Association_recovery/analyse_association_recovery.R
```

## Prerequisites and configuration

The production stores of the fossil temporal and spatial genus models, the pinned association records in `Outputs/Data/`, the ceiling store of [#184] and the spatial grid (`Data/Input/spatial_grid.csv`) must exist. Production stores are only read: the runner compares their metadata checksums before and after the run and stops on any change.

The design lives in the `association_recovery` block of `project_paleo_association_recovery` (`Configuration/Profiles/Main/Paleo/association_recovery.yml`). The stage profiles `_temporal` and `_regional` inherit it, and the smoke profile is `project_paleo_association_recovery_smoke` (`Configuration/Profiles/Validation/association_recovery_smoke.yml`). The block holds the pinned record file, the selection rule, the variants, the seeds, the controls, the fitting and convergence settings, the frozen decision rule and the similarity settings. The settings of the analysis script are in `association_recovery_analysis`.

The refits need the GPU and the `{sjSDM}` Python environment, and the go-ahead of the project lead for each stage.

## Outputs and interpretation

The store `Data/targets/paleo_association_recovery/pipeline_paleo_association_recovery` holds every refit as a record (matrix, taxa, regularisation, convergence, fit time), the pairwise similarities of the replicates, the ceiling per model and variant, the ceiling pooled per stage, continent and variant, and the strength of every matrix (mean and maximum absolute correlation, share above 0.1).

The decision rule was frozen before the full run:

- The bands are those of [#184]: `sound` at ≥ 0.85, `usable` at 0.65–0.85 and `noise_dominated` at ≤ 0.65, on the `union_zero` statistic (`shared` is reported alongside).
- A model is recovered under a variant when its median ceiling is ≥ 0.85, at least 8 of its 10 seeds converged, and its production-seed refit converged.
- Each variant is applied to a whole axis; no model chooses its own variant.

`analyse_association_recovery.R` writes `Outputs/Tables/paleo_association_recovery_*_<date>.csv` and figures in `Outputs/Figures/Association_recovery/`:

- **Ceiling table:** each model and variant, with its site and taxon counts, the strength of the production-seed matrix against the production matrix, and the production cross-validation gap. The gap is the out-of-fold negative log-likelihood per response of the candidate without a covariance penalty minus that of the selected candidate, for models whose penalty came from their own cross-validation. A ceiling measures stability, not overfitting, and the gap shows how much the penalty helped prediction.
- **Counts per axis:** sound, usable, noise-dominated and recovered models per variant, stage and continent.
- **Temporal decay what-if:** the decay of the unpenalised slices alone and with the recovered slices of each variant, uncorrected and ceiling-corrected, fitted as in the ceiling analysis. Pairs of two unpenalised slices are computed once; each variant adds the pairs with a recovered slice. Recovered slices take their own measured ceiling. Unpenalised slices keep, in every slice set, the ceiling of the unpenalised-only set: measured, or interpolated in log(site count) among the measured unpenalised slices of the continent as in [#184]. So a pair of two unpenalised slices is corrected identically in every set, and the script stops with an error if it is not.
- **Nested-extent coverage:** how many local and regional units could enter the nested comparison of [#187], before and after recovery, with all comparable pairs and with pairs within a factor of 2 in taxon number.
- **Figures:** the ceiling against site count per variant, and the corrected decay curves of each slice set.

The smoke profile writes to `Data/Temp/association_recovery_smoke/`. It lowers the seed requirement to 2 and the permutations and bootstrap draws to 19, so its numbers only check the code.

How recovered models enter the paper is decided at the January 2027 methods meeting. The choice of the ridge variant, the selection rule, the substitution rule and the what-if design are AI contributions to be declared in the manuscript's AI statement.

## Regeneration and retirement

The refit store does not track the production stores: the refits read them inside their commands. After a production refit of any selected model, remove the refit store with `targets::tar_destroy(store = "Data/targets/paleo_association_recovery/pipeline_paleo_association_recovery")` and run the stages again. A run with unchanged production stores reuses every finished refit, and a later stage keeps the branches of the earlier ones. If a refit fails, the others go on and the runner lists the failed targets. Retire the workflow when the manuscript is submitted, or when the methods decision on the penalised models no longer depends on it. Related: [#248], [#238], [#184], [#183], [#187].

<!-- Issue and pull-request links -->

[#182]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/182
[#183]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/183
[#184]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/184
[#187]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/187
[#238]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/238
[#248]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/248
