"""Yield prediction endpoints, with a small real model trained here (no Oracle, no notebooks run).

Run:  python -m pytest -q
"""
import json
import sys
from pathlib import Path

import numpy as np
import pandas as pd
import pytest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "notebooks"))

import joblib  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402
from sklearn.ensemble import HistGradientBoostingRegressor  # noqa: E402

import agri_ml  # noqa: E402
from app import chatbot, predictor as predictor_mod  # noqa: E402
from app.demo_db import CROPS, DemoDatabase  # noqa: E402
from app.main import app, get_db  # noqa: E402


def small_bundle(models_dir: Path, model_id: int = 1) -> Path:
    """Train three tiny models on made-up rows with the real input preparation, and save like notebook 6."""
    rng = np.random.default_rng(0)
    n = 1500
    crop_ids = [c for c, *_ in CROPS[:4]]
    raw = pd.DataFrame({
        "CROP_ID": rng.choice(crop_ids, n), "DISTRICT_ID": rng.choice([11, 24, 43, 52], n), "SEASON_LETTER": rng.choice(list("AB"), n),
        "SOWING_PERIOD_CODE": rng.integers(1, 5, n), "SEED_TYPE_CODE": rng.integers(1, 4, n), "FARMER_SEX": rng.choice(list("MF"), n),
        **{c: rng.choice(["Y", "N"], n) for c in agri_ml.BINARY},
        "PLOT_AREA_HA": rng.uniform(0.02, 0.8, n), "AREA_SHARE_PCT": 100.0, "PLANTING_DENSITY_PCT": 100.0,
        "FARMER_AGE": rng.integers(20, 80, n), "CONSUMPTION_QUINTILE": rng.integers(1, 6, n)})
    raw["PROVINCE_ID"] = raw["DISTRICT_ID"] // 10
    raw["CULTIVATED_AREA_HA"] = raw["PLOT_AREA_HA"]
    y = 1000 * (1 + (raw["CROP_ID"] % 7)) * np.where(raw["INORGANIC_FERTILIZER_USED"] == "Y", 1.4, 1.0) * rng.lognormal(0, 0.4, n)
    X = agri_ml.prepare_features(raw)
    cats = {c: [str(v) for v in X[c].cat.categories] for c in agri_ml.CATEGORICAL}
    ylog = agri_ml.target_to_log(y)
    mk = lambda **kw: HistGradientBoostingRegressor(max_iter=40, categorical_features="from_dtype", random_state=0, **kw)  # noqa: E731
    bundle = {"version_label": "yield-gb-test", "models": {"point": mk().fit(X, ylog),
              "low": mk(loss="quantile", quantile=0.1).fit(X, ylog), "high": mk(loss="quantile", quantile=0.9).fit(X, ylog)},
              "features": agri_ml.FEATURES, "categories": cats, "crops": {c: n for c, n, *_ in CROPS[:4]},
              "adjust_log": 0.05, "coverage": 0.8, "training_rows": n, "test_scores": {"MAE": 1.0, "R2_log": 0.4, "median_error_pct": 50},
              "test_coverage": 0.8, "trained_at": "2026-12-11T00:00:00", "algorithm": "test", "versions": {}, "model_id": model_id}
    models_dir.mkdir(parents=True, exist_ok=True)
    joblib.dump(bundle, models_dir / "yield-gb-test.joblib")
    (models_dir / "active.json").write_text(json.dumps({"file": "yield-gb-test.joblib", "model_id": model_id}))
    return models_dir / "yield-gb-test.joblib"


@pytest.fixture()
def client(tmp_path, monkeypatch):
    nb_dir = tmp_path / "notebooks"
    nb_dir.mkdir()
    (nb_dir / "agri_ml.py").write_text((ROOT / "notebooks" / "agri_ml.py").read_text())
    small_bundle(nb_dir / "models", model_id=1)
    real = predictor_mod.Predictor(nb_dir)
    monkeypatch.setattr(predictor_mod, "_predictor", real)
    db = DemoDatabase()
    db.models[0]["artifact_path"] = "notebooks/models/yield-gb-test.joblib"
    app.dependency_overrides[get_db] = lambda: db
    chatbot._ref_cache.update(at=0.0, data=None)
    yield TestClient(app), db, real
    app.dependency_overrides.clear()


def login(c, user="viewer", pw="Viewer#2026"):
    r = c.post("/auth/token", data={"username": user, "password": pw})
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


FORM = {"crop_id": 101, "district_id": 43, "season_letter": "A", "area_ha": 0.25, "seed_type_code": 2,
        "inorganic_fertilizer": True, "organic_fertilizer": False, "pesticide": False, "irrigated": False}


def test_model_info(client):
    c, _, _ = client
    info = c.get("/predictions/model", headers=login(c)).json()
    assert info["ready"] is True and info["version_label"] == "yield-gb-test" and len(info["crops"]) == 4


def test_estimate_is_not_saved(client):
    c, db, _ = client
    r = c.post("/predictions/estimate", headers=login(c), json=FORM)
    out = r.json()
    assert r.status_code == 200 and out["low_kg_ha"] <= out["predicted_yield_kg_ha"] <= out["high_kg_ha"]
    assert out["predicted_production_kg"] == pytest.approx(out["predicted_yield_kg_ha"] * 0.25, rel=1e-3)
    assert db.predictions == []


def test_save_and_history(client):
    c, db, _ = client
    h = login(c)
    r = c.post("/predictions", headers=h, json=FORM)
    assert r.status_code == 201, r.text
    assert r.json()["prediction_id"] == 1 and len(db.predictions) == 1
    hist = c.get("/predictions/mine", headers=h).json()
    assert hist[0]["low_kg_ha"] == r.json()["low_kg_ha"]          # the range is stored with the prediction
    other = c.get("/predictions/mine", headers=login(c, "officer", "Officer#2026")).json()
    assert other == []                                             # users only see their own


def test_fertilizer_changes_the_estimate(client):
    c, _, _ = client
    h = login(c)
    a = c.post("/predictions/estimate", headers=h, json=FORM).json()["predicted_yield_kg_ha"]
    b = c.post("/predictions/estimate", headers=h, json={**FORM, "inorganic_fertilizer": False}).json()["predicted_yield_kg_ha"]
    assert a > b


def test_bad_inputs_are_refused(client):
    c, _, _ = client
    h = login(c)
    assert c.post("/predictions/estimate", headers=h, json={**FORM, "area_ha": 0}).status_code == 422
    assert c.post("/predictions/estimate", headers=h, json={**FORM, "season_letter": "D"}).status_code == 422
    assert c.post("/predictions/estimate", headers=h, json={**FORM, "crop_id": 999}).status_code == 400
    with pytest.raises(ValueError):                                # rule 17 in the shared code
        agri_ml.inputs_to_row({"CROP_ID": 101, "TOTAL_HARVEST_KG": 5})


def test_save_refused_when_file_and_oracle_disagree(client):
    c, db, _ = client
    db.models[0]["model_id"] = 2                                   # Oracle's active model is another version
    r = c.post("/predictions", headers=login(c), json=FORM)
    assert r.status_code == 409 and db.predictions == []


def test_no_model_yet(client, tmp_path, monkeypatch):
    c, _, _ = client
    monkeypatch.setattr(predictor_mod, "_predictor", predictor_mod.Predictor(tmp_path / "empty"))
    info = c.get("/predictions/model", headers=login(c)).json()
    assert info["ready"] is False and "notebook 6" in info["message"]
    assert c.post("/predictions/estimate", headers=login(c), json=FORM).status_code == 409


def test_models_and_activation(client):
    c, db, real = client
    admin = login(c, "admin", "Admin#2026")
    rows = c.get("/models", headers=admin).json()
    assert rows[0]["file_on_server"] is True
    assert c.put("/admin/models/1/activate", headers=login(c)).status_code == 403
    r = c.put("/admin/models/1/activate", headers=admin)
    assert r.status_code == 200 and json.loads(real.pointer.read_text())["model_id"] == 1


def test_chartbot_expected_yield(client):
    c, _, _ = client
    h = login(c)
    refs = chatbot.load_refs(DemoDatabase(), "viewer")
    assert chatbot.plan_with_rules("what maize yield can I expect in Musanze?", [], refs)["intent"] == "predict_yield"
    body = c.post("/chat", headers=h, json={"message": "What maize yield can I expect in Musanze?"}).json()
    assert body["plan"]["intent"] == "predict_yield"
    assert body["chart"]["labels"] == ["Without fertilizer", "With fertilizer"]
    ask = c.post("/chat", headers=h, json={"message": "what maize yield can I expect?"}).json()
    assert "district" in ask["reply"].lower()
