from __future__ import annotations

import json

from backend import live_federated_client


def test_reactivates_already_synchronized_version_after_rollback(tmp_path, monkeypatch):
    label_store = tmp_path / "data" / "federated_local" / "confirmed_labels.jsonl"
    monkeypatch.setattr(live_federated_client.settings, "fl_label_store", label_store)
    checkpoint = tmp_path / "data" / "federated_local" / "models" / "federated_global_v0001"
    checkpoint.mkdir(parents=True)
    live_federated_client.service._bloom = object()

    result = live_federated_client._activate_synchronized_checkpoint(checkpoint, 1)

    active = json.loads((label_store.parent / "active_bloom_model.json").read_text(encoding="utf-8"))
    assert result["activated"] is True
    assert active["model_version"] == 1
    assert active["model_dir"] == str(checkpoint)
    assert live_federated_client.service._bloom is None
