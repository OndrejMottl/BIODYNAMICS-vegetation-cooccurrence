# Scoped calibration run 20261206_081839

Stage 02 calibration of `paleo_spatial_genus`, `paleo_spatial_family` and `paleo_temporal_genus` (phase B1 of the VegVault 2.0.0 rebuild), started by the B1 driver on 2026-12-06 at 08:18.

The master was stopped on 2026-12-07 at about 05:58 (local time), with the researcher's approval, before it wrote this summary. The files here were rebuilt afterwards with `summarise_sjsdm_cv_calibration_run()` from the run's `component_status.csv`, the archived evidence and the saved results. Two rows of the component status were added by hand:

- `paleo_temporal_america` genus: `stopped`. The representative rejected every iteration rung from 500 to 32,000 and was in the first sampling rung when stopped. Its checkpoint is kept.
- `paleo_temporal_europe` genus: `ok`. It was calibrated on its own after the stop (2026-12-07, 06:35-06:51 local time), not by this master.

The six spatial representatives finished in this run. Their budgets were published on 2026-12-07 by a publication scoped to `paleo_spatial_genus` and `paleo_spatial_family`, followed by configuration generation and the configuration check. `paleo_temporal_genus` was not published.

The evidence of the six spatial representatives has an empty `run_provenance`, because git did not resolve the commit in the run's environment at the time. The commit was `c3693046`.
