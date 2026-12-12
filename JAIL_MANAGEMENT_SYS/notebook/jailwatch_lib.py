"""
JailWatch helper library used by the analysis notebook.

Two data sources are supported:

* source="oracle"  -> reads the cleaned data from the JailWatch Oracle views
                      (v_nb_daily_counts, v_facility_status, ...) with python-oracledb.
                      This is the normal mode once the SQL scripts have been run.
* source="csv"     -> re-applies EXACTLY the same cleaning rules as the PL/SQL
                      package ETL_PKG to the raw CSV with pandas. It is used to
                      reproduce / cross-check the Oracle results without a database.

Every rule below has the same code as the rows of table DQ_RULES.
"""
from __future__ import annotations

import os
import numpy as np
import pandas as pd

# ---------------------------------------------------------------- constants
MEDIAN_MIN_FOR_CHECKS = 20       # outlier / zero rules only apply when the jail's median >= 20
EXTREME_FACTOR = 5               # > 5x or < 1/5 of the median  -> rejected (EXTREME_OUTLIER)
MODERATE_FACTOR = 3              # > 3x or < 1/3 of the median  -> loaded + flagged (OUTLIER_MODERATE)
FLOW_SPIKE_MIN = 50              # admissions > population AND > 50 -> flagged (FLOW_SPIKE)
MIN_DAYS_HISTORY = 30            # fewer reported days -> INSUFFICIENT_HISTORY
STALE_DAYS = 90                  # last scrape older than as_of - 90 days -> STALE


def round_half_up(x):
    """Oracle ROUND() rounds .5 away from zero; pandas rounds to even. Values are >= 0 here."""
    return np.floor(x + 0.5)


# ---------------------------------------------------------------- CSV mode
def clean_from_csv(path: str):
    """Return (counts, facilities, rejects, flags, stats) exactly like ETL_PKG would."""
    raw = pd.read_csv(path, dtype=str, keep_default_na=False)
    raw["stg_row_id"] = np.arange(1, len(raw) + 1)
    rows_read = len(raw)

    def num(col):
        return pd.to_numeric(raw[col].replace("", np.nan), errors="coerce")

    raw["d_date"] = pd.to_datetime(raw["Date"], format="%Y-%m-%d", errors="coerce")
    raw["d_last"] = pd.to_datetime(raw["Last_Scraped"], format="%Y-%m-%d", errors="coerce")
    raw["n_pop"] = num("Population_Interpolated")
    raw["n_adm"] = num("Admissions_Interpolated")
    raw["n_rel"] = num("Releases_Interpolated")

    # facility reference data (one row per roster)
    fac = (raw.groupby("Roster_ID")
              .agg(state_code=("State", "max"),
                   first_scraped=("First_Scraped", "min"),
                   last_scraped=("Last_Scraped", "max"),
                   as_of=("As_Of", "max"),
                   median_population=("n_pop", "median"))
              .reset_index().rename(columns={"Roster_ID": "roster_id"}))
    fac["facility_type"] = np.where(fac.roster_id.str.endswith("-All"), "STATEWIDE", "LOCAL")
    fac["facility_name"] = fac.roster_id.str[3:].str.replace("_", " ")
    for c in ("first_scraped", "last_scraped"):
        fac[c] = pd.to_datetime(fac[c])
    fac["as_of"] = pd.to_datetime(fac["as_of"].str[:10])

    df = raw.merge(fac[["roster_id", "median_population"]], left_on="Roster_ID",
                   right_on="roster_id", how="left")
    df = df.sort_values("stg_row_id")
    df["rn"] = df.groupby(["Roster_ID", "Date"]).cumcount() + 1
    df["pop"] = round_half_up(df.n_pop)
    df["adm"] = df.n_adm.round(2)
    df["rel"] = df.n_rel.round(2)
    med = df.median_population

    # ---- reject rules, same order as ETL_PKG.validate_row
    reason = pd.Series(pd.NA, index=df.index, dtype="object")

    def rej(mask, code):
        nonlocal reason
        m = mask & reason.isna()
        reason[m] = code

    rej(df.roster_id.isna(), "UNKNOWN_FACILITY")
    rej(df.d_date.isna(), "BAD_DATE")
    rej((df.Population_Interpolated == ""), "MISSING_POPULATION")
    rej(df.n_pop.isna() | ((df.Admissions_Interpolated != "") & df.n_adm.isna())
        | ((df.Releases_Interpolated != "") & df.n_rel.isna()), "BAD_NUMBER")
    rej((df.n_pop < 0) | (df.n_adm < 0) | (df.n_rel < 0), "NEGATIVE_VALUE")
    rej(df.rn > 1, "DUPLICATE")
    rej(df.d_date > df.d_last, "AFTER_LAST_SCRAPE")
    rej((df["pop"] == 0) & (med >= MEDIAN_MIN_FOR_CHECKS), "ZERO_POPULATION")
    rej((med >= MEDIAN_MIN_FOR_CHECKS) &
        ((df["pop"] > EXTREME_FACTOR * med) | (df["pop"] < med / EXTREME_FACTOR)), "EXTREME_OUTLIER")
    df["reject_code"] = reason

    rejects = df[df.reject_code.notna()]
    good = df[df.reject_code.isna()].copy()

    # ---- flags (row is loaded but marked)
    flags = []
    m = good.n_adm.isna() | good.n_rel.isna()
    flags.append(good.loc[m, ["Roster_ID", "d_date"]].assign(flag_code="MISSING_FLOW"))
    gm = good.median_population
    m = (gm >= MEDIAN_MIN_FOR_CHECKS) & ((good["pop"] > MODERATE_FACTOR * gm) | (good["pop"] < gm / MODERATE_FACTOR))
    good["is_outlier"] = m
    flags.append(good.loc[m, ["Roster_ID", "d_date"]].assign(flag_code="OUTLIER_MODERATE"))
    m = (good.adm > good["pop"]) & (good.adm > FLOW_SPIKE_MIN)
    flags.append(good.loc[m, ["Roster_ID", "d_date"]].assign(flag_code="FLOW_SPIKE"))
    flags = pd.concat(flags, ignore_index=True)

    counts = pd.DataFrame({
        "roster_id": good.Roster_ID, "state_code": good.State, "count_date": good.d_date,
        "population": good["pop"].astype(int), "admissions": good.adm, "releases": good.rel,
        "is_interpolated": np.where(good.Missing_Indicator == "1", "Y", "N"),
        "is_outlier": good.is_outlier,
    }).reset_index(drop=True)

    # ---- facility finalisation (ETL_PKG.finalize_facilities)
    agg = counts.groupby("roster_id").agg(latest_count_date=("count_date", "max"),
                                          days_reported=("count_date", "size"))
    fac = fac.merge(agg, on="roster_id", how="left")
    last_pop = counts.sort_values("count_date").groupby("roster_id").tail(1).set_index("roster_id").population
    fac["latest_population"] = fac.roster_id.map(last_pop)
    c2 = counts[~counts.is_outlier].merge(fac[["roster_id", "latest_count_date"]], on="roster_id")
    c2 = c2[c2.count_date > c2.latest_count_date - pd.Timedelta(days=365)]
    p95 = c2.groupby("roster_id").population.quantile(0.95)
    fac["baseline_capacity"] = np.ceil(fac.roster_id.map(p95))
    as_of = fac.as_of.max()
    fac["status"] = np.select(
        [fac.days_reported.fillna(0) < MIN_DAYS_HISTORY,
         fac.last_scraped < as_of - pd.Timedelta(days=STALE_DAYS)],
        ["INSUFFICIENT_HISTORY", "STALE"], "ACTIVE")
    fac["occupancy_pct"] = (100 * fac.latest_population / fac.baseline_capacity).round(1)

    stats = {
        "rows_read": rows_read,
        "rows_loaded": len(counts),
        "rows_rejected": len(rejects),
        "rows_flagged": flags[["Roster_ID", "d_date"]].drop_duplicates().shape[0],
        "population_rounded": int((good.n_pop % 1 != 0).sum()),
        "interpolated_rows": int((counts.is_interpolated == "Y").sum()),
        "reject_by_code": rejects.reject_code.value_counts().to_dict(),
        "flag_by_code": flags.flag_code.value_counts().to_dict(),
        "facility_status": fac.status.value_counts().to_dict(),
    }
    return counts, fac, rejects, flags, stats


# ---------------------------------------------------------------- Oracle mode
def connect(user=None, password=None, dsn=None):
    import oracledb
    return oracledb.connect(user=user or os.getenv("JW_USER", "jailwatch"),
                            password=password or os.getenv("JW_PASSWORD", "JailWatch#2026"),
                            dsn=dsn or os.getenv("JW_DSN", "localhost:1521/XEPDB1"))


def load_from_oracle(conn):
    q = lambda sql: pd.read_sql(sql, conn)
    counts = q("SELECT roster_id, state_code, count_date, population, admissions, releases, "
               "is_interpolated, is_outlier FROM v_nb_daily_counts")
    counts.columns = [c.lower() for c in counts.columns]
    counts["is_outlier"] = counts.is_outlier.eq("Y")
    counts["count_date"] = pd.to_datetime(counts.count_date)
    fac = q("SELECT * FROM v_facility_status")
    fac.columns = [c.lower() for c in fac.columns]
    return counts, fac


# ---------------------------------------------------------------- forecasting (same as FORECAST_PKG)
MA_WINDOW = 28        # moving average of the last 28 days
LR_WINDOW = 90        # linear trend fitted on the last 90 days
TEST_DAYS = 30        # back-test window
HORIZON = 30          # forecast horizon


def _series(counts_one):
    s = counts_one[~counts_one.is_outlier].set_index("count_date").population.sort_index()
    return s


def forecast_methods(s: pd.Series, train_end: pd.Timestamp, horizon_dates):
    """Return dict method -> predicted values for horizon_dates, trained on data <= train_end."""
    tr = s[s.index <= train_end]
    ma = tr[tr.index > train_end - pd.Timedelta(days=MA_WINDOW)].mean()
    lr = tr[tr.index > train_end - pd.Timedelta(days=LR_WINDOW)]
    x = (lr.index - train_end).days.values.astype(float)
    y = lr.values.astype(float)
    if len(x) >= 2 and x.var() > 0:
        b = ((x - x.mean()) * (y - y.mean())).sum() / ((x - x.mean()) ** 2).sum()
        a = y.mean() - b * x.mean()
    else:
        b, a = 0.0, y.mean()
    hx = np.array([(d - train_end).days for d in horizon_dates], dtype=float)
    return {"MOVING_AVG": np.full(len(hx), ma), "LINEAR_TREND": np.maximum(a + b * hx, 0)}


def backtest(counts, fac):
    """Back-test both methods on the last TEST_DAYS days of every eligible jail."""
    elig = fac[(fac.status == "ACTIVE") & (fac.facility_type == "LOCAL")].roster_id
    out = []
    for rid, g in counts[counts.roster_id.isin(elig)].groupby("roster_id"):
        s = _series(g)
        last = s.index.max()
        recent = s[s.index > last - pd.Timedelta(days=120)]
        if len(recent) < 60:
            continue
        train_end = last - pd.Timedelta(days=TEST_DAYS)
        test = s[s.index > train_end]
        if len(test) < 10:
            continue
        p = forecast_methods(s, train_end, test.index)
        row = {"roster_id": rid, "n_test": len(test)}
        for m, v in p.items():
            err = np.abs(test.values - v)
            row[f"{m}_mae"] = err.mean()
            row[f"{m}_mape"] = 100 * (err / np.maximum(test.values, 1)).mean()
        out.append(row)
    bt = pd.DataFrame(out)
    bt["best_method"] = np.where(bt.LINEAR_TREND_mae < bt.MOVING_AVG_mae, "LINEAR_TREND", "MOVING_AVG")
    return bt
