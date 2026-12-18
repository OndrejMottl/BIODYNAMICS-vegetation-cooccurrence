# Association matrix validation

## Purpose and backstory

The manuscript compares the residual association structure of fitted `{sjSDM}` models: the taxon × taxon correlation matrix that remains after the climate and spatial components. Stage 04 component `05_build_association_matrix_records.R` builds one record per expected model with that matrix and the data it was fitted to. Before that code existed, an uncommitted exploration of the June 2026 temporal fits reported the similarity of these matrices between time slices (Spearman correlation of the off-diagonal elements on the shared taxa). The scripts here check that the committed functions reproduce those numbers, so that a difference is found and explained rather than carried into the similarity analyses.

## Status and entry point

Status: active; run when the association-record functions change.

```powershell
rig run -r 4.5.1 R/03_Supplementary_analyses/Validation/Association_matrices/check_temporal_association_reproduction.R
```

## Prerequisites and configuration

Run from the repository root with the pinned R version. The script reads the archived June 2026 temporal stores in `Data/targets/_archive/2026-11-23_june_temporal_fits/` (Europe and America) and the spatial grid. It only reads the stores: it compares the checksum of each store's target metadata before and after the run and stops if any changed. Never run `tar_make()` in the archive. The run takes about two minutes, most of it the project setup.

## Outputs and interpretation

The script writes to `Documentation/Reports/Model_evaluation/association_matrices_2026-12/`:

- `june_temporal_slice_pair_similarity.csv`: every pair of fitted slices per continent, with the lag, the shared and union taxon counts and the Spearman similarity on the shared taxa;
- `june_temporal_reproduction_check.csv`: each reported value next to the recomputed one, with `flag_matches_rounding` (similarities within 0.0005, counts exactly).

The reported values are: Europe 500 vs 1000 years, 0.386 on 56 shared taxa; Europe 500 vs 1500 years, 0.413 on 54 shared taxa; 595 slice pairs from 35 slices in Europe and 741 pairs from 39 slices in North America. Slices whose selected model is `NULL` in the archive get the status `model_null` and are not compared. A row that does not match points to a difference between the committed extraction and the exploration; explain it before using the records.

## Regeneration and retirement

Rerun after any change to the functions in `R/Functions/Modelling/Association/`. The inline similarity statistic is replaced by the tested association-similarity functions when they are added; the check stays useful as long as the June archive exists.
