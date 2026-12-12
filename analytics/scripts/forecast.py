#!/usr/bin/env python3
"""Compare Moving Average vs Linear Regression for yearly displaced population per country of asylum.
Evaluation: rolling-origin one-year-ahead backtest (no look-ahead). Results are ESTIMATES, not certainties.
    python forecast.py --source csv|oracle [--window 3] [--train-years 10] [--origins 8] [--horizon 3]
"""
import argparse
import numpy as np, pandas as pd
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from data_access import load, displaced_by_country_year, GREAT_LAKES, ROOT

OUT = ROOT / "analytics" / "forecasting"; OUT.mkdir(parents=True, exist_ok=True)
CH = ROOT / "analytics" / "charts"; CH.mkdir(parents=True, exist_ok=True)

def ma_forecast(y, window):  return float(np.mean(y[-window:]))
def lr_forecast(x, y, x_new, n):
    xs, ys = x[-n:], y[-n:]
    if len(xs) < 3: return float(ys[-1])
    slope, intercept = np.polyfit(xs, ys, 1)
    return float(max(0.0, intercept + slope * x_new))

def backtest(series, window, train_years, origins):
    """series: Series indexed by year. Predict year t+1 using only years <= t, for the last `origins` origins."""
    yrs = series.index.to_numpy(); vals = series.to_numpy(dtype=float); rows = []
    for k in range(len(yrs) - origins, len(yrs)):
        if k < max(window, 5): continue
        x_tr, y_tr = yrs[:k], vals[:k]; actual = vals[k]
        rows.append({"year": int(yrs[k]), "actual": actual, "ma": ma_forecast(y_tr, window), "lr": lr_forecast(x_tr, y_tr, yrs[k], train_years)})
    return pd.DataFrame(rows)

def metrics(bt, col):
    e = bt[col] - bt["actual"]; nz = bt["actual"] != 0
    return {"MAE": e.abs().mean(), "RMSE": float(np.sqrt((e ** 2).mean())),
            "MAPE": float((e[nz].abs() / bt.loc[nz, "actual"]).mean() * 100) if nz.any() else np.nan,
            "abs_err": e.abs().sum(), "actual_sum": bt["actual"].sum()}

def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--source", choices=["csv", "oracle"], default="csv")
    ap.add_argument("--window", type=int, default=3); ap.add_argument("--train-years", type=int, default=10)
    ap.add_argument("--origins", type=int, default=8); ap.add_argument("--horizon", type=int, default=3); a = ap.parse_args()
    dc = displaced_by_country_year(load(a.source)["population"])
    n = dc.groupby("data_year")["asylum_iso3"].nunique(); last = int(n[n >= 0.7 * n.max()].index.max()); dc = dc[dc.data_year <= last]
    top = dc[dc.data_year == last].nlargest(15, "total_population").asylum_iso3.tolist()
    names = dc.drop_duplicates("asylum_iso3").set_index("asylum_iso3")["asylum_country"]
    results, fc_rows, bt_all = [], [], []
    for iso in sorted(set(top) | set(GREAT_LAKES)):
        s = dc[dc.asylum_iso3 == iso].groupby("data_year")["total_population"].sum().sort_index()
        s = s.reindex(range(int(s.index.min()), last + 1)).interpolate(limit_area="inside") if len(s) else s   # fill internal gaps only
        s = s.dropna()
        if len(s) < 15: print(f"skip {iso}: only {len(s)} years"); continue
        bt = backtest(s, a.window, a.train_years, a.origins); bt["iso3"] = iso; bt_all.append(bt)
        for m, col in (("Moving average", "ma"), ("Linear regression", "lr")):
            results.append({"iso3": iso, "country": names[iso], "method": m, **metrics(bt, col)})
        x, y = s.index.to_numpy(), s.to_numpy(float)
        ma_val = ma_forecast(y, a.window); slope = np.polyfit(x[-a.train_years:], y[-a.train_years:], 1)[0]
        for h in range(1, a.horizon + 1):
            fc_rows.append({"iso3": iso, "country": names[iso], "year": last + h, "last_observed": y[-1], "ma_estimate": ma_val,
                            "lr_estimate": lr_forecast(x, y, last + h, a.train_years), "lr_slope_per_year": slope})
    res, fc = pd.DataFrame(results), pd.DataFrame(fc_rows)
    res.to_csv(OUT / "backtest_metrics_by_country.csv", index=False); pd.concat(bt_all).to_csv(OUT / "backtest_predictions.csv", index=False)
    agg = res.groupby("method").agg(mean_MAPE=("MAPE", "mean"), median_MAPE=("MAPE", "median"), mean_MAE=("MAE", "mean"),
                                    mean_RMSE=("RMSE", "mean"), abs_err=("abs_err", "sum"), actual=("actual_sum", "sum"))
    agg["WAPE_pct"] = 100 * agg.abs_err / agg.actual; agg = agg.drop(columns=["abs_err", "actual"]); agg.to_csv(OUT / "method_comparison.csv")
    p = res.pivot(index="iso3", columns="method", values="MAPE"); wins = (p["Linear regression"] < p["Moving average"]).sum(); total = len(p)
    better = agg["WAPE_pct"].idxmin()
    # growth candidates from the linear trend
    h = fc[fc.year == last + a.horizon].copy(); h["lr_change_pct"] = 100 * (h.lr_estimate - h.last_observed) / h.last_observed.replace(0, np.nan)
    h["lr_change_abs"] = h.lr_estimate - h.last_observed; cand = h[h.lr_slope_per_year > 0].sort_values("lr_change_abs", ascending=False)
    fc.to_csv(OUT / "forecasts.csv", index=False); cand.to_csv(OUT / "locations_where_demand_may_increase.csv", index=False)
    fig, axs = plt.subplots(2, 3, figsize=(14, 7)); sel = (cand.head(3).iso3.tolist() + [g for g in GREAT_LAKES if g not in cand.head(3).iso3.tolist()])[:6]
    for ax, iso in zip(axs.ravel(), sel):
        s = dc[dc.asylum_iso3 == iso].groupby("data_year")["total_population"].sum().sort_index(); s = s[s.index >= last - 20]
        f = fc[fc.iso3 == iso]; ax.plot(s.index, s.values / 1e3, "k-o", ms=3, label="observed"); 
        ax.plot(f.year, f.ma_estimate / 1e3, "b--s", ms=4, label="moving avg (est.)"); ax.plot(f.year, f.lr_estimate / 1e3, "r--^", ms=4, label="linear reg. (est.)")
        ax.set_title(names[iso], fontsize=10); ax.set_ylabel("thousand people")
    axs[0, 0].legend(fontsize=7); fig.suptitle("Observed displaced population and 3-year ESTIMATES by two methods"); fig.tight_layout(); fig.savefig(CH / "08_forecast_comparison.png", dpi=150)
    md = [f"# Forecast comparison (generated {pd.Timestamp.today().date()})\n",
          f"Series: yearly displaced population (REF+ASY+IDP+OIP) by country of asylum, {len(p)} countries (Great Lakes focus countries plus the 15 largest hosts in {last}), data up to {last}.\n",
          f"**Data preparation.** Sum the four displaced categories per country and year; fill only interior gaps by linear interpolation; require >= 15 years.\n",
          f"**Methods.** Moving average: mean of the last {a.window} observations (flat forecast). Linear regression: OLS trend on the last {a.train_years} years.\n",
          f"**Evaluation.** Rolling-origin backtest: for each of the last {a.origins} years, forecast one year ahead using only earlier data; metrics MAE, RMSE, MAPE and WAPE.\n",
          "## Method comparison\n", agg.round(2).to_markdown() if hasattr(agg, "to_markdown") and _has_tabulate() else agg.round(2).to_string(), "\n",
          f"**Result on this dataset.** By WAPE the better method is **{better}**; linear regression has the lower MAPE in {wins} of {total} countries.\n",
          f"**Forecast period.** {last+1}-{last+a.horizon} (estimates, not certainties).\n",
          "## Locations where demand may increase (positive linear trend, ranked by projected absolute change)\n", cand.head(10)[["country", "last_observed", "lr_estimate", "lr_change_abs", "lr_change_pct"]].round(1).to_string(index=False), "\n",
          "## Limitations\n- Displacement changes abruptly with conflict; both methods are blind to future shocks.\n- Annual points only; few observations per country; no covariates (conflict events, funding, climate).\n"
          "- Moving average cannot project growth by construction; linear regression can overshoot after a plateau.\n- Statistics are end-of-year stocks, not flows; definitions and coverage change over time.\n"
          "- The backtest uses recent years only; results may differ in other periods.\n"]
    (OUT / "forecast_summary.md").write_text("\n".join(md)); print("\n".join(md))

def _has_tabulate():
    try: import tabulate; return True
    except Exception: return False
if __name__ == "__main__": main()
