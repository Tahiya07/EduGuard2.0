"""Convenience entry point for experiments/federated/scripts/select_and_deploy_best_fl_checkpoint.py."""
from pathlib import Path
import runpy, sys
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
runpy.run_path(str(ROOT / r"experiments/federated/scripts/select_and_deploy_best_fl_checkpoint.py"), run_name="__main__")
