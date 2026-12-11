"""Yield predictions for the API.

The model is the file that notebook 6 saved and marked active in notebooks/models/active.json.
All model code lives in notebooks/agri_ml.py, so training and predicting prepare inputs the
same way. The file is loaded on first use and loaded again when active.json changes.

In demo mode (AGRI_DEMO=1) a simple made-up formula stands in for the model.
"""
import json
import os
import sys
import threading
from pathlib import Path
from typing import Optional

from .config import BACKEND_DIR, settings

NOTEBOOKS_DIR = Path(os.getenv("NOTEBOOKS_DIR", str(BACKEND_DIR / "notebooks")))


class ModelNotReady(Exception):
    """No usable model: notebook 6 has not been run, or the file is missing."""


def to_inputs(p: dict) -> dict:
    """Form fields (lower case, booleans) -> model inputs (column names, Y/N)."""
    yn = lambda v: None if v is None else ("Y" if v else "N")   # noqa: E731
    return {
        "CROP_ID": p["crop_id"], "DISTRICT_ID": p["district_id"], "SEASON_LETTER": p["season_letter"],
        "PLOT_AREA_HA": p["area_ha"], "AREA_SHARE_PCT": p.get("area_share_pct") or 100,
        "SEED_TYPE_CODE": p.get("seed_type_code"),
        "INORGANIC_FERTILIZER_USED": yn(p.get("inorganic_fertilizer")),
        "ORGANIC_FERTILIZER_USED": yn(p.get("organic_fertilizer")),
        "PESTICIDE_USED": yn(p.get("pesticide")), "IRRIGATED": yn(p.get("irrigated")),
        "ANTI_EROSION_USED": yn(p.get("anti_erosion")), "MECHANISATION_USED": yn(p.get("mechanisation")),
    }


class Predictor:
    def __init__(self, notebooks_dir: Path = NOTEBOOKS_DIR):
        self.notebooks_dir = Path(notebooks_dir)
        self.models_dir = self.notebooks_dir / "models"
        self.pointer = self.models_dir / "active.json"
        self._lock = threading.Lock()
        self._loaded_key = None
        self._bundle = None
        self._agri_ml = None

    # ------------------------------------------------------------- loading
    def agri_ml(self):
        if self._agri_ml is None:
            if not (self.notebooks_dir / "agri_ml.py").exists():
                raise ModelNotReady(f"agri_ml.py not found in {self.notebooks_dir}")
            if str(self.notebooks_dir) not in sys.path:
                sys.path.insert(0, str(self.notebooks_dir))
            import agri_ml  # noqa: PLC0415
            self._agri_ml = agri_ml
        return self._agri_ml

    def bundle(self) -> dict:
        if not self.pointer.exists():
            raise ModelNotReady("No yield model is active yet. Run notebook 6 (06_save_and_register.ipynb).")
        pointer = json.loads(self.pointer.read_text())
        path = self.models_dir / pointer["file"]
        if not path.exists():
            raise ModelNotReady(f"The active model file {pointer['file']} is missing from {self.models_dir}.")
        key = (str(path), path.stat().st_mtime, self.pointer.stat().st_mtime)
        with self._lock:
            if key != self._loaded_key:
                self._bundle = self.agri_ml().load_model_bundle(path)
                self._loaded_key = key
        return self._bundle

    # ------------------------------------------------------------- use
    def info(self) -> dict:
        b = self.bundle()
        return {k: b.get(k) for k in ("version_label", "model_id", "trained_at", "algorithm", "training_rows",
                                       "test_scores", "test_coverage", "coverage", "features", "versions")} | {
            "crops": [{"crop_id": int(k), "crop_name": v} for k, v in sorted(b["crops"].items(), key=lambda kv: kv[1])],
            "demo": False}

    def predict(self, form: dict) -> dict:
        b = self.bundle()
        if int(form["crop_id"]) not in {int(k) for k in b["crops"]}:
            raise ValueError("The model does not cover this crop: it had fewer than 300 survey records.")
        out = self.agri_ml().predict_from_inputs(b, to_inputs(form))
        out["crop_name"] = b["crops"].get(int(form["crop_id"])) or b["crops"].get(str(form["crop_id"]))
        return out

    def file_for(self, artifact_path: Optional[str]) -> Optional[Path]:
        """The saved file that a registered version points to, if it is on this computer."""
        if not artifact_path:
            return None
        path = self.models_dir / Path(artifact_path.replace("\\", "/")).name
        return path if path.exists() else None

    def set_active(self, file: Path, model_id: int, version: str) -> None:
        from datetime import datetime  # noqa: PLC0415
        self.pointer.write_text(json.dumps({"file": file.name, "version": version, "model_id": model_id,
                                            "activated_at": datetime.now().isoformat(timespec="seconds")}, indent=2))


class DemoPredictor(Predictor):
    """Made-up formula for demo mode. Clearly labelled; never used with the real database."""
    TYPICAL = {101: 1900, 106: 900, 107: 1300, 305: 9000, 110: 9500, 111: 7000, 301: 8000, 103: 1200,
               102: 4800, 122: 800, 104: 1500, 123: 750}

    def __init__(self):
        super().__init__()
        from .demo_db import CROPS  # noqa: PLC0415
        self.crops = {c: n for c, n, *_ in CROPS}

    def info(self) -> dict:
        return {"version_label": "demo-formula", "model_id": 1, "trained_at": None, "demo": True,
                "algorithm": "demo formula (no real model in demo mode)", "training_rows": 0,
                "test_scores": {"MAE": 1916.0, "RMSE": 3968.0, "R2": 0.356, "R2_log": 0.424, "median_error_pct": 50.5},
                "test_coverage": 0.80, "coverage": 0.80, "features": [], "versions": {},
                "crops": [{"crop_id": c, "crop_name": n} for c, n in sorted(self.crops.items(), key=lambda kv: kv[1])]}

    def predict(self, form: dict) -> dict:
        crop = int(form["crop_id"])
        if crop not in self.crops:
            raise ValueError("The model does not cover this crop: it had fewer than 300 survey records.")
        y = self.TYPICAL.get(crop, 1500) * (0.9 + (int(form["district_id"]) % 7) * 0.04)
        y *= 1.25 if form.get("inorganic_fertilizer") else 1.0
        y *= 1.08 if form.get("organic_fertilizer") else 1.0
        y *= 1.15 if form.get("irrigated") else 1.0
        y *= 1.10 if form.get("seed_type_code") == 2 else 1.0
        y *= {"A": 1.0, "B": 0.92, "C": 0.8}.get(form["season_letter"], 1.0)
        return {"predicted_yield_kg_ha": round(y, 1), "low_kg_ha": round(y * 0.4, 1), "high_kg_ha": round(y * 2.6, 1),
                "coverage": 0.8, "model_id": 1, "version": "demo-formula", "crop_name": self.crops[crop]}


_predictor = None


def get_predictor() -> Predictor:
    global _predictor
    if _predictor is None:
        _predictor = DemoPredictor() if settings.demo_mode else Predictor()
    return _predictor
