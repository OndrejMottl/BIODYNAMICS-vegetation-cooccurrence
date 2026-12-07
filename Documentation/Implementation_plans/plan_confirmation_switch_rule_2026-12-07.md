# Plan: accept a calibration budget when repeat confirmation consistently prefers the runner-up

**Status:** approved by Ondřej on 7 Dec 2026 (the confirmation-switch option, revised after an independent review, with all open decisions settled as recommended; the alternatives not chosen are listed under "Later (after submission)"). Implemented on branch `calibration-confirmation-switch` (created from `main` at `c3693046`), in the worktree `D:\GITHUB\BIODYNAMICS_vegetation_cooccurrence_conf`.

## Context

Stage 02 calibration, run for the fossil models as the first step of refitting them on VegVault 2.0.0, accepted all six fossil spatial genus and family representatives and the temporal Europe genus representative. The temporal America genus representative (`timeslice_1500` on the 2.0.0 data; `timeslice_2500` in October) was rejected at every iteration rung that reached a confirmation (500, 1000, 8000, 16,000 and 32,000 iterations; at 2000 and 4000 the screening winner changed between adjacent rungs, so no confirmation ran). It was stopped in the first sampling rung (run `20261206_081839`, see `Documentation/Reports/Model_calibration/sjsdm_cv_fit_budget/scoped_runs/20261206_081839/`).

At every confirmed rung the same two candidates reach confirmation (`alpha_cov` 0.5, `alpha_spatial` 0.5, `lambda_cov` 0, `lambda_coef` 0; `lambda_spatial` 0 or 0.1). The third-ranked screening candidate is 3.4–4.3% behind, so the choice of the two confirmation candidates is not the problem.

| Rung (iterations) | Screening (repeat 1, folds 1–3) | Confirmation repeat 1, folds 1–3 only | Confirmation repeat 1, 5 folds | Confirmation repeat 2, 5 folds |
| --- | --- | --- | --- | --- |
| 500 | `lambda_spatial = 0` by 0.74% | `lambda_spatial = 0` by 0.57% | `lambda_spatial = 0.1` by 1.8% | `lambda_spatial = 0.1` by 3.0% |
| 1000 | `lambda_spatial = 0` by 0.66% | `lambda_spatial = 0` by 0.24% | `lambda_spatial = 0.1` by 2.1% | `lambda_spatial = 0.1` by 3.6% |
| 8000 | `lambda_spatial = 0` by 0.39% | `lambda_spatial = 0` by 0.51% | `lambda_spatial = 0.1` by 2.4% | `lambda_spatial = 0.1` by 4.5% |
| 16,000 | `lambda_spatial = 0` by 0.82% | `lambda_spatial = 0` by 0.02% | `lambda_spatial = 0.1` by 3.0% | `lambda_spatial = 0.1` by 4.0% |
| 32,000 | `lambda_spatial = 0` by 0.01% | `lambda_spatial = 0` by 0.06% | `lambda_spatial = 0.1` by 2.6% | `lambda_spatial = 0.1` by 4.2% |

Screening and confirmation use the same fold partition: screening fits folds 1–3 of the repeat-1 five-fold partition, and on those three folds confirmation repeat 1 agrees with screening at every rung. The preference flips on folds 4–5 of repeat 1 and on repeat 2. America has 72 test locations per fold, and the fold-to-fold spread of the loss (SD 0.007–0.016) is larger than the difference between the two candidates (about 0.005), so three folds are not a representative subset for this representative. The cause is therefore the small, unrepresentative screening subset, not the iteration budget: the confirmation loss of the `lambda_spatial = 0.1` candidate stays between 0.1768 and 0.1800 from 500 to 32,000 iterations, and screening rank correlations between adjacent rungs are 0.976–1.0. All 292 fits passed the convergence check; early stopping did not trigger in 2 of the 20 confirmation fits at 1000 iterations (7 of 20 at 500), which ran to the iteration cap.

The current rule (`select_sjsdm_cv_calibration_budget()` with `evaluate_sjsdm_cv_repeat_confirmation()`, called from `run_sjsdm_cv_calibration_benchmark()`) accepts a rung only when repeat 2 confirms the screening winner, either as the exact winner or within the 2% loss tolerance. Confirmation repeat 1 does not enter that decision. The tolerance itself was raised from 1% to 2% on 12 Sep 2026 after the paleo regional functional-type representative showed a persistent, budget-independent 1.18–1.67% disagreement (`plan_calibration_near_ties_restart_safety_2026-09-12.md`). This is the second change of the confirmation rule made after a failing case; the methods text and the co-author note state both, with the rationale below.

All 20 current calibration checkpoints were checked on 7 Dec 2026: only temporal America has rejected confirmations. A rule that acts only after a rejected confirmation therefore changes no accepted budget.

## Rule

The calibration certifies that the CV fit budget is stable; the screening subset only shortlists candidates. Production tuning still chooses the hyperparameters over the full grid with five folds and three repeats.

At each rung *k* that reaches a confirmation, the existing route is tried first: repeat 2 confirms the screening winner exactly or within the 2% tolerance. If it does not, rung *k* is accepted with the confirmation winner *c\** when all of the following hold:

1. the confirmation at rung *k* is complete (every candidate in both repeats has all five folds, converged and finite), *c\** wins both repeats, and *c\** is not the screening winner;
2. the reference rung is the largest earlier rung with a stored, complete confirmation that contains *c\**, and *c\** also wins both repeats there;
3. the mean confirmation loss of *c\** changes by at most the relative loss tolerance (2%) between the reference rung and rung *k*, checked for each repeat separately.

Rungs are evaluated in ascending order and the first rung that passes is accepted. The rule can fire only after at least one earlier rejected confirmation. The accepted iteration budget is the one of rung *k*; `n_iter_max` follows the existing rule (four times the initial budget, at most 64,000).

Every newly accepted row records `confirmation_rule`, `acceptance_route` (`repeat_two_confirmation` or `confirmation_switch`), `screening_candidate_id` (the screening winner), `candidate_id` (the accepted candidate), and the switch evidence (`confirmation_switch_candidate_id`, `confirmation_switch_reference_budget_order`, `confirmation_switch_loss_change_repeat_one`, `confirmation_switch_loss_change_repeat_two`, `confirmation_switch_loss_tolerance`, `confirmation_switch_confirmed`). The screening-level fields (`rank_correlation`, `relative_loss_change`, `next_winner_unchanged`) and the `repeat_two_*` fields keep their meaning as screening and repeat-2 evidence.

For temporal America the rule accepts rung 2 (1000 iterations): the reference rung is 1, the `lambda_spatial = 0.1` candidate wins both repeats at both rungs, and its loss changes by 0.3% (repeat 1) and 1.3% (repeat 2). That gives 1000/4000, the value already published for America and Asia in `Configuration/Profiles/Main/Paleo/temporal.yml`.

## Versions and re-evaluation

- The result contract stays `sjsdm_cv_adaptive_calibration_v5`, so accepted evidence of all groups stays current and the Stage 03 fitting checks and publication are unaffected.
- The checkpoint contract moves to `sjsdm_cv_adaptive_calibration_checkpoint_v6`, whose signature includes the confirmation rule. A version-5 checkpoint is accepted as an earlier policy (as the 1% to 2% change was handled): its fits are reused, the rejected rungs are reset, and the loop re-evaluates the stored screening and confirmation fits in order. The result records `checkpoint_migration_status = "reused_v5_policy_fit_evidence"`.
- For temporal America this accepts rung 2 from the stored fits, with no new fit. Only representatives without an accepted result reach the benchmark, so no accepted representative is re-evaluated.

## Implementation

- Branch `calibration-confirmation-switch` from `main`, in a separate worktree, because the B1 spatial fitting runs in the main checkout and loads the calibration functions at each component start. Merge only after that fitting has finished.
- New function `evaluate_sjsdm_cv_confirmation_switch()` (one file, roxygen, mirrored test), tests first.
- `run_sjsdm_cv_calibration_benchmark()`: after a rejected repeat-2 confirmation, evaluate the switch; add the accepted-row fields; checkpoint contract v6 with v5 prior-policy reuse. New tests first: a switch accepted at the first eligible rung; no switch at the first confirmation; no switch when the repeats disagree; no switch when the loss changes by more than the tolerance; a non-adjacent reference rung; re-evaluation of a fully rejected v5 checkpoint with no new fit.
- Calibration README: the rule, its rationale and the version change.
- Then: re-evaluate temporal America from its checkpoint (Stage 02 calibration component), publish `paleo_temporal_genus` (scoped), regenerate and check the configuration, and fit the temporal components.

## Later (after submission)

- Make confirmation repeat 1 part of the decision in general, or screen all candidates on all five folds. Both address the cause (the screening subset) rather than its symptom, but either would change the checkpoint signature of every group and require recalibration, which the B1 freeze rules out before submission.
- Check the `n_taxa = 32` in the representative inventory for temporal America against the 50–53 taxa retained in its folds.

## Disclosure

An independent AI review (7 Dec 2026) contributed methodological analysis of this rule. If the rule is described in the manuscript, mention it in the AI statement.

The manuscript methods (`Documentation/Manuscript/sections/03_methods.qmd`) do not yet describe the CV fit-budget calibration, and no Round 1 co-author note exists yet. When either is written, it must state both changes of the confirmation rule (the 2% repeat-2 tolerance and the confirmation switch) and why each was made. The switch applies to every later calibration too (for example the modern genus recalibration and the temporal family and functional-type calibrations), where it can accept a smaller budget than the repeat-2 rule alone would. The rule is described in the Stage 02 README and in `Documentation/Materials/main_analysis_workflow_guide.md`.
