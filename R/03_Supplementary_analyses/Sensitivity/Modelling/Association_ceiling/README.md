# Reproducibility ceiling of association matrices

## Purpose and backstory

The residual association matrices of the fitted `{sjSDM}` models are compared across time slices, spatial extents and levels of organisation. Two fits of identical data need not give the same matrix: the covariance is estimated by stochastic optimisation and can be shrunk by a penalty. This workflow measures that reproducibility ceiling ([#184]). It refits production fossil-pollen models with new seeds and on random 50 % and 75 % taxon subsets, with identical data, regularisation and fitting budget, and compares the matrices with the similarity statistics of the temporal analysis ([#183]): `union_zero` (all taxa, absent pairs set to 0) and `shared` (shared taxa only). The `rarefied` statistic is not measured here.

The models were agreed on 20 Dec 2026:

- **Temporal slices without a covariance penalty:** Europe 6, 12 and 17 cal ka BP (17 cal ka BP is a low-coverage model) and North America 6 and 12 cal ka BP.
- **Penalised contrast:** Europe and North America 14 cal ka BP.
- **Spatial genus models:** local `eu_r005_l006`, regional `eu_r005` and continental Europe.

The decision bands and the matrix-size rule were frozen in [#184] before any refit was inspected.

## Status and entry point

Status: active sensitivity workflow for the Round 1 results skeleton.

Supported entry points:

- `run_association_ceiling.R` runs the refits, with the stage as its argument: `manifest` (default, fits nothing), `smoke` (one European slice) or `full` (about 130 GPU fits, about 2 h).
- `analyse_association_ceiling.R` writes the tables and figures from the full store, and the ceiling-corrected temporal half-life. Run it after the stage 04 decay component `06_analyse_paleo_temporal_association_decay.R`, whose latest tables it reads, and before the figures of stage 05, which draw the corrected decay.

Run from the repository root with the pinned R:

```powershell
rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/Association_ceiling/run_association_ceiling.R smoke
rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/Association_ceiling/run_association_ceiling.R full
rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/Association_ceiling/analyse_association_ceiling.R
```

## Prerequisites and configuration

The production stores of the fossil temporal (Europe, North America) and spatial genus models must exist. They are only read: the runner compares their metadata checksums before and after the run and stops on any change. The design lives in the `association_ceiling` block of the profiles `project_paleo_association_ceiling` (`Configuration/Profiles/Main/Paleo/association_ceiling.yml`) and `project_paleo_association_ceiling_smoke` (`Configuration/Profiles/Validation/association_ceiling_smoke.yml`). That block holds:

- the models;
- the seeds and the taxon-subset fractions;
- the frozen decision rule;
- the similarity settings;
- the convergence thresholds.

The full run needs the GPU and the `{sjSDM}` Python environment, and the go-ahead of the project lead.

`analyse_association_ceiling.R` needs no GPU. Besides the refit store of this workflow and the latest tables of the stage 04 decay component, it reads:

- the store `Data/targets/paleo_penalised_ridge` (last component of stage 03), for the ceilings of the ridge slices;
- `Outputs/Tables/paleo_association_recovery_temporal_pairs_<date>.csv` (`analyse_association_recovery.R` in the folder `Association_recovery`), for the comparison of penalty forms. The script stops when these pairs differ from the current ones.

Its settings are in the block `association_ceiling_analysis` of the same profiles.

## Outputs and interpretation

The store `Data/targets/paleo_association_ceiling/pipeline_paleo_association_ceiling` holds every refit as a record (residual correlation matrix, taxa, regularisation, convergence and fit time), the pairwise similarities, and three summaries:

- **Ceiling per model and pooled:** the median similarity of two converged seed replicates of the same model, with its range. It also gives the refit with the production seed against the stored production model (a check that the refit path reproduces the production fit) and the decision band.
- **Matrix-size summary:** the similarity of taxon-subset refits to the full seed replicates on the retained taxa, against the ceiling on the same taxa, and the 0.05 rule.

The paper-level verdict is the pooled ceiling of each continent: the median of all converged seed-pair similarities, pooled across the unpenalised temporal slices of that continent, on the `union_zero` statistic (`shared` is reported alongside):

| Ceiling | Band | Meaning |
| --- | --- | --- |
| ≥ 0.85 | `sound` | Ceiling-corrected results are the main analysis. |
| 0.65–0.85 | `usable` | Ceiling correction is mandatory and every claim is relative to the ceiling. |
| ≤ 0.65 | `noise_dominated` | The decay paper is not supported. |

The penalised contrast measures the half-lasso fits of production, whose matrices are nearly empty ([#238]). Its ceiling is a labelled contrast, not part of the verdict, and is not used for the correction: the association records replace these fits with ridge refits ([#252]).

`analyse_association_ceiling.R` writes `Outputs/Tables/paleo_association_ceiling_*_<date>.csv` and figures in `Outputs/Figures/Association_ceiling/`. The ceiling-corrected decay is fitted for two slice sets (column `slice_set`): all fitted slices (`all_fitted`) and the slices without a covariance penalty (`unpenalised`). It is supplementary: slices share most of their sites, and chance patterns at shared sites make slices close in time look alike, which the ceiling does not correct, because it compares refits of the same sites. The main result on the speed of change compares separate groups of sites (stage 04 component `07_analyse_paleo_association_change.R`). It applies only to the `union_zero` and `shared` statistics, which have a measured ceiling:

- Each pair is divided by the square root of the product of its two ceilings.
- Ceilings of slices without a covariance penalty that were not replicated are interpolated linearly in log(site count) between the replicated slices of the continent, and held at the nearest measured value outside that range.
- Every ridge slice takes the ceiling measured on its own ridge refits (store `Data/targets/paleo_penalised_ridge`, up to ten seeds per slice) and does not enter that interpolation, because reproducibility depends on the penalty.
- Ceiling uncertainty is reported as a range but not propagated.

**Loss of similarity per kyr, not corrected for shared sites.** `paleo_association_ceiling_corrected_decay_loss_<date>.csv` gives the loss of corrected similarity per kyr, averaged over lags of 2 to 10 kyr (key `loss_separation_window`), with the half-life beside it. The word speed is kept for the main result of stage 04. The half-life is the lag over which the similarity above the fitted floor halves; half-life and floor compensate each other in the fit, so differences in half-life must not be read as differences in speed. The intervals use the converged bootstrap fits only, and are somewhat too narrow where many fits do not converge (North America).

**Similarity at a fixed lag through time, exploratory and not corrected for shared sites.** `paleo_association_fixed_lag_by_age_<date>.csv` and the figure `association_fixed_lag_by_age_<date>` show the corrected similarity of slices 2 kyr apart against their age, as published and with no covariance penalty in any slice. The similarity follows the number of sites of the smaller slice closely (`paleo_association_fixed_lag_correlation_<date>.csv`), and the ceiling does not correct for few sites, because it compares refits of the same data. Low values must therefore not be read as fast change until the number of sites is controlled ([#186]).

Three exploratory tables show how the decay on the main slice set of this analysis depends on the penalty form:

- `paleo_association_penalty_form_similarity_<date>.csv`: mean similarity at lags of 2 to 6 kyr by the number of ridge slices in the pair, with those slices refitted with ridge or without a penalty (read from the pairs of the recovery analysis);
- `paleo_association_penalty_form_covariates_<date>.csv`: the sensitivity covariate model of the stage 04 decay component (lag, sites, shared taxa, penalty class, data coverage), fitted to the corrected similarities; the baseline of the penalty class is the pair of two ridge slices;
- `paleo_association_penalty_form_decay_<date>.csv`: the corrected decay and the loss per kyr of all fitted slices for two other sets of pairs (column `pair_set`): without the pairs of one ridge slice and one slice without a penalty (`without_mixed_pairs`), and with the ridge slices refitted without a penalty (`no_penalty_refits`).

## Regeneration and retirement

Rerun the full stage only when the production models of the listed slices or units are refitted. The refit store does not track the production stores: the refits read them inside their commands, so a plain rerun after a production refit would skip every refit as up to date and keep the old matrices (the production-seed check would still show 1, because both sides would be old). Before such a rerun, remove the refit store with `targets::tar_destroy(store = "Data/targets/paleo_association_ceiling/pipeline_paleo_association_ceiling")`, then run the full stage. A run with unchanged production stores reuses its store. If a refit fails, the other refits go on, the runner lists the failed targets, and a rerun reuses every finished refit. Retire the workflow when the manuscript is submitted, or when the decision record of [#184] no longer depends on it. Related: [#184], [#183], [#238], [#186].

<!-- Issue and pull-request links -->

[#183]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/183
[#184]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/184
[#186]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/186
[#238]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/238
[#252]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/252
