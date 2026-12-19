# Association matrix validation

## Purpose and backstory

The manuscript compares the residual association structure of fitted `{sjSDM}` models: the taxon × taxon correlation matrix that remains after the climate and spatial components. Stage 04 component `05_build_association_matrix_records.R` builds one record per expected model with that matrix and the data it was fitted to. Before that code existed, an uncommitted exploration of the June 2026 temporal fits reported the similarity of these matrices between time slices (Spearman correlation of the off-diagonal elements on the shared taxa). The scripts here check that the committed functions reproduce those numbers, so that a difference is found and explained rather than carried into the similarity analyses, and that the stored matrices equal what `sjSDM::getCor()` returns, because the records compute the correlation from the stored `sigma` of each model instead of calling `getCor()`.

## Status and entry point

Status: active; run when the association-record functions change.

```powershell
rig run -r 4.5.1 R/03_Supplementary_analyses/Validation/Association_matrices/check_temporal_association_reproduction.R
rig run -r 4.5.1 R/03_Supplementary_analyses/Validation/Association_matrices/check_residual_correlation_against_getcor.R
```

## Prerequisites and configuration

Run from the repository root with the pinned R version. The script reads the archived June 2026 temporal stores in `Data/targets/_archive/2026-11-23_june_temporal_fits/` (Europe and America) and the spatial grid. It only reads the stores: it compares the checksum of each store's target metadata before and after the run and stops if any changed. Never run `tar_make()` in the archive. The run takes about two minutes, most of it the project setup.

The `getCor()` check reads the latest `data_association_matrix_records` in `Outputs/Data/` and the model stores it names, again read-only with checksums. It needs the sjSDM Python environment, because `getCor()` rebuilds each model in Python.

## Outputs and interpretation

The script writes to `Documentation/Reports/Model_evaluation/association_matrices_2026-12/`:

- `june_temporal_slice_pair_similarity.csv`: every pair of fitted slices per continent, with the lag, the shared and union taxon counts and the Spearman similarity on the shared taxa;
- `june_temporal_reproduction_check.csv`: each reported value next to the recomputed one, with `flag_matches_rounding` (similarities within 0.0005, counts exactly);
- `residual_correlation_getcor_check.csv`: one row per fitted record with the number of taxa and the largest absolute difference from `sjSDM::getCor()`. The script stops with an error when a difference exceeds 1e-5, is not a number, or the dimensions differ.

The reported values are: Europe 500 vs 1000 cal yr BP, 0.386 on 56 shared taxa; Europe 500 vs 1500 cal yr BP, 0.413 on 54 shared taxa; 595 slice pairs from 35 slices in Europe and 741 pairs from 39 slices in North America. Slices whose selected model is `NULL` in the archive get the status `model_null` and are not compared. A row that does not match points to a difference between the committed extraction and the exploration; explain it before using the records.

## Regeneration and retirement

Rerun after any change to the functions in `R/Functions/Modelling/Association/`; rerun the `getCor()` check after every rebuild of the association records. The inline similarity statistic is replaced by the tested association-similarity functions when they are added; the check stays useful as long as the June archive exists.
