# Figshare Bloom classification data

This folder contains the train, validation, and test splits used for EduGuard Bloom classifier experiments. They are based on **Exam Question Datasets**, Figshare DOI [10.6084/m9.figshare.22597957](https://doi.org/10.6084/m9.figshare.22597957), licensed CC BY 4.0. The underlying corpus combines exam questions from several cited datasets; see the Figshare record for attribution and the source articles.

| File | Rows | Use |
|---|---:|---|
| `figshare_bloom_v1_train.csv` | 1,631 | Classifier training |
| `figshare_bloom_v1_val.csv` | 349 | Model selection/validation |
| `figshare_bloom_v1_test.csv` | 350 | Held-out evaluation |

The checked-in `figshare_audit.json` records a source audit. It reports small normalized-question overlaps across these splits, so disclose this when interpreting evaluation results. These are classification labels and questions, not Bloom rewrite pairs; do not use them as target-rewrite supervision. Please preserve Figshare attribution and CC BY 4.0 terms when redistributing.
