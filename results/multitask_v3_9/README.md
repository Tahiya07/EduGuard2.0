# v3.9 evaluation outputs

Separate `validation/` and `test/` folders hold the evaluation records for the Qwen 1.5B EduGuard v3.9 run. Each contains metrics, extended metrics, predictions, environment/configuration records, selection/subset manifests, and judge reports where available. `paper_figures_tables/` contains the corresponding paper-ready figures, figure data, tables, qualitative examples, and the evidence manifest.

The test folder is held-out evaluation evidence; do not use it for model selection. The evidence manifests record input/output SHA-256 values and generation metadata. Model weights are not included. Human-rating export files were omitted because the repository's paper documentation says the human-evaluation ratings are empty; automated judge results remain labeled as such and must not be presented as human ground truth.
