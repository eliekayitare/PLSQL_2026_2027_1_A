"""Shared helpers for the AgriInsight yield-model notebooks.

The notebooks import this file, so the connection and the safety checks are
written once. Data comes from Oracle through AGRI_APP, acting for an
administrator (AGRI_ML_PKG.TRAINING_DATA needs the ADMINISTRATOR role), exactly
like the website does. A copy is kept in notebooks/data/ so the later notebooks run
without the database.
"""
import json
import os
from contextlib import contextmanager
from datetime import datetime
from pathlib import Path

import pandas as pd

ML_DIR = Path(__file__).resolve().parent
BACKEND_DIR = ML_DIR.parent
DATA_DIR = ML_DIR / "data"
MODELS_DIR = ML_DIR / "models"
TRAINING_CSV = DATA_DIR / "training_data.csv"
TRAINING_INFO = DATA_DIR / "training_data.json"

TARGET = "TARGET_YIELD_KG_HA"

# identifiers and labels: useful for grouping and charts, never model inputs
ID_COLUMNS = ["PRODUCTION_ID", "FARMER_ID", "SEASON_CODE", "CROP_NAME", "DISTRICT_NAME"]

# rule 17: the same list the database enforces on MODEL_FEATURE
FORBIDDEN_FEATURES = {"TOTAL_HARVEST_KG", "HARVESTED_KG", "REMAINING_KG", "YIELD_KG_HA",
                      "HARVEST_STATUS", "TARGET_YIELD_KG_HA"}


def _settings() -> dict:
    """Read backend/.env, the same file the API uses."""
    try:
        from dotenv import load_dotenv
        load_dotenv(BACKEND_DIR / ".env")
    except ImportError:
        pass
    return {
        "user": os.getenv("DB_USER", "AGRI_APP"),
        "password": os.getenv("DB_PASSWORD", ""),
        "dsn": os.getenv("DB_DSN", "localhost:1521/XEPDB1"),
        "schema": os.getenv("DB_SCHEMA", "AGRI"),
        "actor": os.getenv("ML_ACTOR", "admin"),   # an application user with the ADMINISTRATOR role
    }


def connect():
    """Open one Oracle connection as AGRI_APP, pointed at the AGRI schema."""
    import oracledb
    s = _settings()
    if not s["password"]:
        raise RuntimeError("DB_PASSWORD is empty. Check backend/.env")
    conn = oracledb.connect(user=s["user"], password=s["password"], dsn=s["dsn"])
    conn.cursor().execute(f"ALTER SESSION SET CURRENT_SCHEMA = {s['schema']}")
    return conn


@contextmanager
def acting_as(conn, username: str = None):
    """Run package calls as an application user, so Oracle checks the role and audits."""
    username = username or _settings()["actor"]
    cur = conn.cursor()
    cur.callproc("AGRI_SEC_PKG.SET_ACTOR", [username])
    try:
        yield cur
    finally:
        cur.callproc("AGRI_SEC_PKG.CLEAR_ACTOR")


def load_training_data(refresh: bool = False, crop_id: int = None) -> pd.DataFrame:
    """Training rows from V_ML_TRAINING_DATA, cached in notebooks/data/training_data.csv.

    refresh=False reads the saved copy if there is one; True always asks Oracle.
    """
    if TRAINING_CSV.exists() and not refresh:
        return pd.read_csv(TRAINING_CSV)

    import oracledb
    with connect() as conn, acting_as(conn) as cur:
        cur.arraysize = 5000
        ref = cur.callfunc("AGRI_ML_PKG.TRAINING_DATA", oracledb.DB_TYPE_CURSOR, [crop_id])
        columns = [d[0] for d in ref.description]
        df = pd.DataFrame(ref.fetchall(), columns=columns)

    DATA_DIR.mkdir(parents=True, exist_ok=True)
    df.to_csv(TRAINING_CSV, index=False)
    TRAINING_INFO.write_text(json.dumps({"rows": len(df), "columns": columns,
                                         "fetched_at": datetime.now().isoformat(timespec="seconds")}, indent=2))
    return pd.read_csv(TRAINING_CSV)   # read back, so types are the same as later runs


def training_info() -> dict:
    return json.loads(TRAINING_INFO.read_text()) if TRAINING_INFO.exists() else {}


def check_no_leakage(feature_columns, quiet: bool = False) -> None:
    """Stop if a harvest or yield column is used as an input (rule 17)."""
    bad = sorted(set(c.upper() for c in feature_columns) & FORBIDDEN_FEATURES)
    if bad:
        raise ValueError(f"Rule 17: these columns may not be model inputs: {bad}")
    if not quiet:
        print(f"Rule 17 check passed: none of the {len(feature_columns)} inputs is a harvest or yield column.")


# ----------------------------------------------------------------- model inputs (notebook 2)
# Each input has one type. The same function prepares data for training (notebooks)
# and for predictions (the API later), so both always see inputs in the same form.
CATEGORICAL = ["CROP_ID", "DISTRICT_ID", "PROVINCE_ID", "SEASON_LETTER",
               "SOWING_PERIOD_CODE", "SEED_TYPE_CODE", "FARMER_SEX"]
BINARY = ["ORGANIC_FERTILIZER_USED", "INORGANIC_FERTILIZER_USED", "PESTICIDE_USED", "IRRIGATED",
          "ANTI_EROSION_USED", "MECHANISATION_USED", "AGROFORESTRY_USED"]
NUMERIC = ["PLOT_AREA_HA", "AREA_SHARE_PCT", "CULTIVATED_AREA_HA", "PLANTING_DENSITY_PCT",
           "FARMER_AGE", "CONSUMPTION_QUINTILE"]
FEATURES = CATEGORICAL + BINARY + NUMERIC

PREP_CONFIG = DATA_DIR / "prep_config.json"
TRAIN_FILE = DATA_DIR / "train.pkl"
TEST_FILE = DATA_DIR / "test.pkl"


def _as_code_text(s: pd.Series) -> pd.Series:
    """Codes become text labels: 101 -> '101', 2.0 -> '2', 'A' stays 'A'. Missing stays missing."""
    if pd.api.types.is_numeric_dtype(s):
        s = s.round().astype("Int64")
    return s.astype("string")


def prepare_features(df: pd.DataFrame, categories: dict = None) -> pd.DataFrame:
    """Turn raw rows into model inputs.

    categories: the category lists saved at training time. A value the model never saw
    (a new crop code, say) becomes missing instead of breaking the prediction.
    """
    X = pd.DataFrame(index=df.index)
    for c in CATEGORICAL:
        v = _as_code_text(df[c])
        cats = (categories or {}).get(c)
        X[c] = pd.Categorical(v, categories=cats) if cats is not None else v.astype("category")
    for c in BINARY:
        X[c] = df[c].map({"Y": 1.0, "N": 0.0})
    for c in NUMERIC:
        X[c] = pd.to_numeric(df[c], errors="coerce")
    return X[FEATURES]


def target_to_log(y_kg_ha):
    """Yield in kg/ha -> the number the model learns: log(1 + yield)."""
    import numpy as np
    return np.log1p(y_kg_ha)


def log_to_target(y_log):
    """Model output -> yield in kg/ha (never below zero)."""
    import numpy as np
    return np.clip(np.expm1(y_log), 0, None)


def load_prepared():
    """Train and test sets and the settings saved by notebook 2."""
    if not TRAIN_FILE.exists():
        raise FileNotFoundError("Run notebook 2 (02_prepare.ipynb) first.")
    config = json.loads(PREP_CONFIG.read_text())
    return pd.read_pickle(TRAIN_FILE), pd.read_pickle(TEST_FILE), config


# ----------------------------------------------------------------- scoring (notebooks 3 to 5)
RESULTS_FILE = DATA_DIR / "results.json"


def score(y_true_kg, y_pred_kg) -> dict:
    """How far predictions are from the real yields.

    MAE: average error in kg/ha. RMSE: like MAE but punishes big misses more.
    R2: share of the variation explained (1 = perfect, 0 = no better than one average for all).
    R2_log: the same on the log scale, fairer across small and large crops.
    median_error_pct: the typical error as a % of the real yield.
    """
    import numpy as np
    from sklearn.metrics import mean_absolute_error, mean_squared_error, r2_score
    t = np.asarray(y_true_kg, dtype=float)
    p = np.asarray(y_pred_kg, dtype=float)
    pos = t > 0
    return {
        "MAE": float(mean_absolute_error(t, p)),
        "RMSE": float(np.sqrt(mean_squared_error(t, p))),
        "R2": float(r2_score(t, p)),
        "R2_log": float(r2_score(np.log1p(t), np.log1p(p))),
        "median_error_pct": float(np.median(np.abs(p[pos] - t[pos]) / t[pos]) * 100),
    }


def scores_by_crop(frame, pred_col: str = "PRED_KG_HA") -> pd.DataFrame:
    """The same scores for each crop, with the crop's median yield for scale."""
    rows = []
    for name, g in frame.groupby("CROP_NAME"):
        s = score(g[TARGET], g[pred_col])
        rows.append({"crop": name, "rows": len(g), "median_yield": float(g[TARGET].median()), **s})
    out = pd.DataFrame(rows).set_index("crop").sort_values("rows", ascending=False)
    out["MAE_%_of_median"] = 100 * out["MAE"] / out["median_yield"]
    return out


def cross_validate(make_model, train: pd.DataFrame, categories: dict, n_folds: int = 5):
    """Train on 4 folds, predict the 5th, five times. Returns (mean scores, per-fold scores, out-of-fold predictions)."""
    import numpy as np
    X = prepare_features(train, categories)
    y = target_to_log(train[TARGET])
    oof = pd.Series(np.nan, index=train.index)
    fold_scores = []
    for k in range(n_folds):
        is_val = train["FOLD"] == k
        model = make_model()
        model.fit(X[~is_val], y[~is_val])
        pred_kg = log_to_target(model.predict(X[is_val]))
        oof[is_val] = pred_kg
        fold_scores.append({"fold": k, **score(train.loc[is_val, TARGET], pred_kg)})
    per_fold = pd.DataFrame(fold_scores).set_index("fold")
    return per_fold.mean().to_dict(), per_fold, oof


def save_result(name: str, scores: dict, notes: str = "") -> pd.DataFrame:
    """Keep each model's cross-validation scores, so later notebooks can compare them."""
    from datetime import datetime
    results = json.loads(RESULTS_FILE.read_text()) if RESULTS_FILE.exists() else {}
    results[name] = {**{k: round(v, 4) for k, v in scores.items()}, "notes": notes,
                     "saved_at": datetime.now().isoformat(timespec="seconds")}
    RESULTS_FILE.write_text(json.dumps(results, indent=2))
    return results_table()


def results_table() -> pd.DataFrame:
    if not RESULTS_FILE.exists():
        return pd.DataFrame()
    t = pd.DataFrame(json.loads(RESULTS_FILE.read_text())).T
    cols = ["MAE", "RMSE", "R2", "R2_log", "median_error_pct", "notes"]
    return t[[c for c in cols if c in t.columns]]


class GroupMedianBaseline:
    """The yardstick: predict the median yield of the same crop, district and season seen in training.

    If that group has fewer than min_rows training rows, it falls back to crop and season,
    then to the crop alone. Works on the log scale, where the median is the same.
    """

    def __init__(self, min_rows: int = 10):
        self.min_rows = min_rows

    def fit(self, X, y):
        d = X[["CROP_ID", "DISTRICT_ID", "SEASON_LETTER"]].astype(str).assign(y=pd.Series(y, index=X.index))
        self.levels_ = []
        for keys in (["CROP_ID", "DISTRICT_ID", "SEASON_LETTER"], ["CROP_ID", "SEASON_LETTER"], ["CROP_ID"]):
            g = d.groupby(keys)["y"].agg(["median", "size"])
            self.levels_.append((keys, g.loc[g["size"] >= self.min_rows, "median"]))
        self.overall_ = float(pd.Series(y).median())
        return self

    def predict(self, X):
        import numpy as np
        d = X[["CROP_ID", "DISTRICT_ID", "SEASON_LETTER"]].astype(str)
        pred = pd.Series(np.nan, index=X.index)
        for keys, medians in self.levels_:
            idx = pd.MultiIndex.from_frame(d[keys]) if len(keys) > 1 else pd.Index(d[keys[0]])
            looked_up = pd.Series(medians.reindex(idx).to_numpy(), index=X.index)
            pred = pred.fillna(looked_up)
        return pred.fillna(self.overall_).to_numpy()


# ----------------------------------------------------------------- likely ranges (notebook 5)
def predict_yield(point_model, low_model, high_model, X, adjust: float = 0.0) -> pd.DataFrame:
    """Predicted yield and a likely range, in kg/ha.

    The three models work on the log scale. `adjust` widens (or narrows, if negative) the
    range on that scale so it covers the share of real yields we promise; notebook 5 measures it.
    """
    import numpy as np
    mid = point_model.predict(X)
    low = low_model.predict(X) - adjust
    high = high_model.predict(X) + adjust
    low, high = np.minimum(low, mid), np.maximum(high, mid)   # the estimate always sits inside its range
    return pd.DataFrame({"PRED_KG_HA": log_to_target(mid), "LOW_KG_HA": log_to_target(low),
                         "HIGH_KG_HA": log_to_target(high)}, index=X.index)


# ----------------------------------------------------------------- saved model (notebook 6, then the API)
ACTIVE_POINTER = MODELS_DIR / "active.json"

# what a person types in the prediction form, and what the model needs that the form does not ask
FORM_DEFAULTS = {"SOWING_PERIOD_CODE": None, "FARMER_SEX": None, "PLANTING_DENSITY_PCT": None,
                 "FARMER_AGE": None, "CONSUMPTION_QUINTILE": None, "ANTI_EROSION_USED": None,
                 "MECHANISATION_USED": None, "AGROFORESTRY_USED": None, "AREA_SHARE_PCT": 100}


def load_model_bundle(path=None) -> dict:
    """Load a saved model file; by default the one notebook 6 marked as active."""
    import joblib
    if path is None:
        if not ACTIVE_POINTER.exists():
            raise FileNotFoundError("No active model yet. Run notebook 6.")
        path = MODELS_DIR / json.loads(ACTIVE_POINTER.read_text())["file"]
    return joblib.load(path)


def inputs_to_row(inputs: dict) -> pd.DataFrame:
    """One prediction request -> one raw row with every model input.

    inputs uses the column names, e.g. {"CROP_ID": 101, "DISTRICT_ID": 24, "SEASON_LETTER": "A",
    "PLOT_AREA_HA": 0.25, "INORGANIC_FERTILIZER_USED": "Y"}. Anything left out counts as unknown,
    which the model handles. Harvest or yield values are refused (rule 17).
    """
    check_no_leakage(list(inputs), quiet=True)
    row = {**FORM_DEFAULTS, **{k.upper(): v for k, v in inputs.items()}}
    if row.get("DISTRICT_ID") is not None and row.get("PROVINCE_ID") is None:
        row["PROVINCE_ID"] = int(row["DISTRICT_ID"]) // 10          # NISR codes: first digit is the province
    if row.get("PLOT_AREA_HA") is not None and row.get("CULTIVATED_AREA_HA") is None:
        share = row.get("AREA_SHARE_PCT") if row.get("AREA_SHARE_PCT") is not None else 100
        row["CULTIVATED_AREA_HA"] = float(row["PLOT_AREA_HA"]) * float(share) / 100
    for c in FEATURES:
        row.setdefault(c, None)
    return pd.DataFrame([{c: row[c] for c in FEATURES}])


def predict_from_inputs(bundle: dict, inputs: dict) -> dict:
    """Estimate and likely range, in kg/ha, for one plot."""
    X = prepare_features(inputs_to_row(inputs), bundle["categories"])
    m = bundle["models"]
    out = predict_yield(m["point"], m["low"], m["high"], X, adjust=bundle["adjust_log"]).iloc[0]
    return {"predicted_yield_kg_ha": round(float(out["PRED_KG_HA"]), 1),
            "low_kg_ha": round(float(out["LOW_KG_HA"]), 1), "high_kg_ha": round(float(out["HIGH_KG_HA"]), 1),
            "coverage": bundle["coverage"], "model_id": bundle.get("model_id"), "version": bundle["version_label"]}
