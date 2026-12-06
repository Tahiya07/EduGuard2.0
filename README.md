# EduGuard 2.0 — research code and supplementary material

This repository is a curated, readable snapshot of the EduGuard application and research assets for inspection and reproduction. It contains application source, federated and multitask training code, selected datasets, evaluation outputs, and the journal supplementary figures/tables. It does not contain downloaded model weights or local user data.

## Repository map

- `backend/` — FastAPI application, authentication, academic-assistant services, and live federated API.
- `frontend/` — Next.js user interface. Large demonstration videos and build output are omitted.
- Root Python modules — shared application components imported by the backend (retrieval, ingestion, Bloom policy, summarization, and model adapters).
- `federated_learning/` — federated experiment launchers and result evidence, with a guide to the canonical code and configs.
- `training/` and `privacy/` — federated learning implementation and privacy evaluation code.
- `experiments/multitask_generation/` — selected training, validation, and evaluation scripts for the multitask generator.
- `data/figshare_bloom_v1/` — Figshare Bloom classification train/validation/test splits, audit, and attribution notes.
- `data/multitask_v3_9/` — Bloom rewrite, QA, and summarization train/validation/test splits with manifest and QC report.
- `results/classifier_evaluation/` — paper classifier metrics, tables, figures, and prediction artifact.
- `results/multitask_v3_9/` — distinct v3.9 validation and held-out test metrics, predictions, manifests, and matching paper figures/tables.
- `paper/supplementary/` — attachable figures, tables, provenance, and labeled proof reports. Alternate manuscript drafts are intentionally not included.
- `scripts/`, `tests/`, and `docs/` — reproduction/setup scripts, regression tests, and deployment notes.
- `dist/` — Windows distribution inventory and instructions; the multi-gigabyte generated binaries are excluded from GitHub Git history.

## Quick start

Use Python 3.10+ and Node.js 20+. Install the Python requirements for the intended workflow, then install the frontend dependencies. Copy `.env.example` to `.env` and set local model paths as needed. Never commit credentials or real user data.

Start the API from the repository root:

```bash
python -m uvicorn backend.main:app --host 127.0.0.1 --port 8000
```

Start the frontend in a second terminal:

```bash
cd frontend
npm ci
npm run dev
```

The application expects separately obtained model files. Configure `BLOOM_MODEL_DIR` and `GENERATOR_MODEL_PATH` using `.env`; model weights are excluded because of their size and upstream distribution terms. See `requirements.txt`, `requirements-training.txt`, and `requirements-federated.txt` for dependency sets.

## Research data and provenance

The dataset manifest and QC report in `data/multitask_v3_9/` describe the included version and its preparation. The source manifest records that the Bloom rewrites are model-assisted and have not been independently verified by subject-matter reviewers; interpret results with that limitation in mind. Human annotation export files are not included. Check source dataset licenses and permissions before redistribution or reuse.

Paper-ready figures/tables and experiment provenance are under `paper/supplementary/` and `paper/provenance/`. See their README and `paper/provenance/final_experiment_inventory.md` for the evidence mapping and limitations. Selected classifier metrics are also preserved under `results/classifier_evaluation/`. Training scripts require the corresponding pretrained base models and may require GPU memory; the checked-in evidence outputs are provided so the reported results can be inspected without retraining.

## Reproducibility entry points

- Rebuild the supplementary bundle: `python scripts/build_paper_attachment.py`
- Run paper evidence validation/figure generation: `python scripts/final_paper_experiments.py --help`
- Dataset and training entry points: see `experiments/multitask_generation/` and `training/README.md`.
- Windows federated setup: `docs/federated_windows_setup.md`.

These files preserve the source checkout's current working versions of relevant recent code, including uncommitted changes present at snapshot time. The original Eduguard checkout was not modified.
