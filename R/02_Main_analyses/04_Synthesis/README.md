# Stage 04: synthesis

Run `01_run_synthesis.R` after stage 03. It builds paleo spatial synthesis, modern spatial synthesis, the matched paleo-modern comparison, and auditable temporal result and sample-density tables. It does not launch tuning or model fitting.

The paleo spatial component (`_components/01_analyse_paleo_spatial_patterns.R`) reads `BIODYNAMICS_PALEO_RESOLUTION_IDS` like the spatial preparation and fitting components. Set to `genus,family`, it combines only those resolutions and skips the functional-type ordination; this is used while the functional-type results wait on the staged rebuild.
