# Refit cost of the modern genus models: evidence (December 2026)

Evidence for the order of the rebuild on VegVault 2.0.0 (`Documentation/Implementation_plans/2026-11-16_model_input_corrections_and_rebuild_plan.md`, Stage B), which fits the vegetation-plot ("modern") models last. Two corrections made in November 2026 enlarge the modern genus model matrices: each community resolution is now classified from the original taxon names ([#218], [#219]), and plot records are filtered by relative abundance ([#205], [#221]). The October 2026 runtimes therefore understate the cost of the modern genus refit. Nothing was refitted for this estimate; it combines recorded runtimes with the observed growth of one trial store.

## Files

| File | Content |
| --- | --- |
| `cz_modern_genus_sizes.csv` | The Czech trial store (`cz_modern/eu_r005_l014`) before (26 Nov 2026) and after (30 Nov 2026) the two corrections: genera after classification, genera after the per-resolution step, and the samples and genera of the genus model matrix. |
| `cz_modern_timing_by_component.csv` | The same two stores: summed target runtimes (minutes) by resolution and component (cross-validation, final fit, variance partition, other). |
| `modern_genus_refit_estimate_by_unit.csv` | Per published modern genus unit (105): the October runtimes of the refit chain by component (from `stage_a_model_input_corrections_2026-11/refit_cost_by_unit.csv`), the genus counts of the October store, the expected growth of the model matrix (`ratio_model`) and the estimated hours under three scenarios. |
| `modern_genus_refit_estimate_summary.csv` | The estimate summed by spatial scale and in total. |

All four are written by `R/03_Supplementary_analyses/One_time/Staged_rebuild/estimate_modern_genus_refit_cost.R`, which only reads the stores. The "before" trial store lies under `Data/Temp/` and may be deleted; these files keep its numbers.

## Czech trial store

The genus model matrix grew from 91 to 471 genera (5.2 times) with almost the same plots (1,860 to 1,892). The October per-resolution step had reduced the 633 classified genera to 100; it now keeps all 633, and the model filters reduce them to 471.

The genus runtimes grew more than in proportion to the matrix: final fit from 0.7 to 9.5 minutes, variance partition from 4.0 to 52.0 minutes, cross-validation from 2.2 to 9.5 minutes. Expressed as runtime ratio = size ratio ^ exponent, the exponents are 1.62 (final fit), 1.57 (partition), 0.89 (cross-validation) and 0.98 (other). Family and functional-type runtimes changed little.

## Estimate for the published units

Each unit's model matrix is assumed to grow as its classified genera grew relative to the October per-resolution step, reduced by the factor seen in the trial store (0.82: the model filters remove a larger share once more genera are kept). For the three continental units, the matrix sizes after the corrections are known from the threshold evidence (`plot_relative_abundance_threshold_2026-11/plot_threshold_filter_effects.csv`, genus at 0.0025: Europe 881, America 710, Asia 398 genera) and are used directly.

| Scale | Units | October (h) | Linear (h) | Trial-store exponents (h) | Quadratic fit and partition (h) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Continental | 3 | 25.1 | 69.8 | 116.5 | 177.4 |
| Regional | 18 | 4.1 | 15.9 | 28.3 | 50.0 |
| Local | 84 | 5.3 | 34.9 | 61.2 | 135.9 |
| Total | 105 | 34.4 | 120.6 | 205.9 | 363.4 |

The central estimate, with the exponents of the trial store, is about 206 GPU hours, against 34 hours recorded in October; the linear and quadratic scenarios bound it at about 121 and 363 hours. The Europe continental unit (19,634 plots, 308 genera in October and 881 now) accounts for about half: 105 hours in the central scenario, 61 to 162 hours in the others.

## Limits

- The exponents come from a single small store (one local unit). Runtimes of larger matrices may scale differently, and the sjSDM fits of the largest matrix (Europe continental) may not fit into GPU memory; neither was tested.
- The growth of the regional and local matrices is extrapolated from their classified genera, not observed.
- The October runtimes are the `seconds` of each target's last build, so they do not include waiting time between targets or reruns.
- Only the genus resolution is estimated; family and functional types changed little in the trial store.

[#205]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/205
[#218]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/issues/218
[#219]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/pull/219
[#221]: https://github.com/OndrejMottl/BIODYNAMICS-vegetation-cooccurrence/pull/221
