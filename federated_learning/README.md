# Federated learning materials

This folder groups runnable entry points and the result artifacts for EduGuard federated-learning experiments. The implementation is kept in `training/federated/` so imports and the backend's separation from training code stay intact. Canonical experiment runners, configs, and supporting scripts live in `experiments/federated/`. This folder's `scripts/` contains convenience launchers for those canonical scripts.

## Contents

- `scripts/` — launchers for the experiment runner, FedAvg/FedProx comparison, deployable model evaluation, checkpoint selection, parity audit, and privacy attack evaluation.
- `results/experiments/` — recorded federated experiment result JSONs, including the 20-round FedAvg/FedProx comparisons and non-IID ablations.
- `results/paper_selection/` — selection, deployment, comparison, parity, and baseline reports used to interpret paper results.
- `results/environment/` — recorded GPU environment check.
- `../training/federated/` — implementation (aggregation, clients, server, simulation, checkpointing, and transport).
- `../experiments/federated/configs/` and `../experiments/federated/COMMAND_MANIFEST.md` — experiment configs and reproduction commands.
- `../paper/supplementary/figures/fig03_fedavg_fedprox_learning_curves.pdf` and `../paper/supplementary/tables/` — paper-ready federated figures/tables.

Run commands from the repository root after installing `requirements-federated.txt`. For example:

```bash
python federated_learning/scripts/run_all_experiments.py --help
python federated_learning/scripts/compare_fedavg_5r_vs_r20.py
```

Re-running training requires the Figshare splits in `data/figshare_bloom_v1/`, the pretrained Qwen base model, and a suitable GPU. Model weights/checkpoints are not included. The reported federated training is simulated across clients in one process; it is not evidence of a live multi-institution deployment. The privacy and differential-privacy status and limitations are documented in the result reports and experiment manifest.
