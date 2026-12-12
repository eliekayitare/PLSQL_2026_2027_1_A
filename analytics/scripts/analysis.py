#!/usr/bin/env python3
"""Answers the six analytical questions, draws the seven charts, writes three data-driven findings.
All numbers are computed from the loaded data at run time; nothing is hard-coded.
    python analysis.py --source csv|oracle
"""
import argparse, pathlib
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
import pandas as pd
from data_access import load, displaced_by_country_year, GREAT_LAKES, DISPLACED_TYPES, TYPE_LABEL, ROOT

CH = ROOT / "analytics" / "charts"; CH.mkdir(parents=True, exist_ok=True)
AN = ROOT / "analytics" / "answers"; AN.mkdir(parents=True, exist_ok=True)
FINDINGS = ROOT / "analytics" / "forecasting" / "findings.md"; FINDINGS.parent.mkdir(parents=True, exist_ok=True)
def save(fig, name): fig.tight_layout(); fig.savefig(CH / name, dpi=150); plt.close(fig); print("chart:", name)
fmt = lambda x: f"{int(round(x)):,}"

# ---------- Q1, Q2 and charts 1-3 (UNHCR, real data) ----------
def latest_complete_year(dc):
    n = dc.groupby("data_year")["asylum_iso3"].nunique()
    return int(n[n >= 0.7 * n.max()].index.max())      # ignore a final year with very few reporting countries

def q1_chart1(dc, year):
    top = dc[dc.data_year == year].nlargest(15, "total_population").sort_values("total_population")
    top.to_csv(AN / "q1_top_host_countries.csv", index=False)
    fig, ax = plt.subplots(figsize=(9, 6)); ax.barh(top.asylum_country, top.total_population / 1e6, color="#1f6f8b")
    ax.set_xlabel("Displaced population (millions)"); ax.set_title(f"Displaced population by country of asylum, {year}\n(refugees + asylum-seekers + IDPs + other in need of protection)")
    save(fig, "01_displaced_population_by_country.png"); return top.sort_values("total_population", ascending=False)

def q2_chart2(dc):
    gl = dc[dc.is_great_lakes == "Y"].pivot_table(index="data_year", columns="asylum_country", values="total_population", aggfunc="sum")
    gl.to_csv(AN / "q2_great_lakes_trend.csv")
    fig, ax = plt.subplots(figsize=(10, 5.5)); (gl / 1e6).plot(ax=ax, marker="o", ms=3)
    ax.set_ylabel("Displaced population (millions)"); ax.set_xlabel("Year"); ax.set_title("Displaced population over time, Great Lakes countries of asylum"); ax.legend(fontsize=8)
    save(fig, "02_population_trends_great_lakes.png"); return gl

def chart3_categories(pop, year):
    d = pop[(pop.data_year == year) & pop.population_type.isin(DISPLACED_TYPES)]
    t = d.groupby("population_type")["total_population"].sum().reindex(DISPLACED_TYPES).fillna(0)
    glt = d[d.is_great_lakes == "Y"].pivot_table(index="asylum_country", columns="population_type", values="total_population", aggfunc="sum").reindex(columns=DISPLACED_TYPES).fillna(0)
    t.to_csv(AN / "q2_world_by_category_latest.csv"); glt.to_csv(AN / "q2_great_lakes_by_category_latest.csv")
    fig, axs = plt.subplots(1, 2, figsize=(12, 5))
    axs[0].bar([TYPE_LABEL[i] for i in t.index], t.values / 1e6, color="#2a9d8f"); axs[0].set_title(f"World, {year}"); axs[0].set_ylabel("millions"); axs[0].tick_params(axis="x", rotation=25)
    (glt.rename(columns=TYPE_LABEL) / 1e6).plot(kind="bar", stacked=True, ax=axs[1]); axs[1].set_title(f"Great Lakes countries of asylum, {year}"); axs[1].set_ylabel("millions"); axs[1].tick_params(axis="x", rotation=25)
    save(fig, "03_population_by_displacement_category.png"); return t, glt

# ---------- operational charts 4-7 (SYNTHETIC operational data, Oracle only) ----------
def ops_charts(ops):
    r, a, u = ops["requests"], ops["activities"], ops["unmet"]
    if r.empty:
        print("operational views are empty (run EXEC pkg_synth.generate)."); return {}
    by_cat = r.groupby("category_name")["request_count"].sum().sort_values()
    fig, ax = plt.subplots(figsize=(8, 5)); ax.barh(by_cat.index, by_cat.values, color="#e9c46a"); ax.set_title("Assistance requests by category (SYNTHETIC data)"); ax.set_xlabel("requests")
    save(fig, "04_assistance_requests_by_category.png")
    r = r.assign(state=r.status.map(lambda s: "Completed" if s == "ADDRESSED" else ("Rejected" if s == "REJECTED" else "Pending")))
    cp = r.pivot_table(index="category_name", columns="state", values="request_count", aggfunc="sum").fillna(0)
    cp["completion_pct"] = 100 * cp.get("Completed", 0) / (cp.get("Completed", 0) + cp.get("Pending", 0)).replace(0, float("nan"))
    cp.to_csv(AN / "q5_completion_by_category.csv")
    fig, ax = plt.subplots(figsize=(9, 5)); cp[[c for c in ("Completed", "Pending", "Rejected") if c in cp]].plot(kind="barh", stacked=True, ax=ax, color=["#2a9d8f", "#e76f51", "#999999"][:cp.shape[1]-1])
    ax.set_title("Completed vs pending assistance requests (SYNTHETIC data)"); save(fig, "05_completed_vs_pending.png")
    ao = a.groupby("org_name")["activity_count"].sum().sort_values(); ao.to_csv(AN / "q4_activities_by_org.csv")
    fig, ax = plt.subplots(figsize=(8, 4)); ax.barh(ao.index, ao.values, color="#457b9d"); ax.set_title("Humanitarian activities by organisation (SYNTHETIC data)"); save(fig, "06_activities_by_organisation.png")
    u = u.assign(label=u.country_iso3 + " / " + u.region_name).sort_values("unmet_requests"); u.to_csv(AN / "q3_unmet_by_region.csv", index=False)
    fig, ax = plt.subplots(figsize=(9, 5)); ax.barh(u.label, u.unmet_requests, color="#e76f51"); ax.set_title("Regional unmet-needs comparison (SYNTHETIC data)"); ax.set_xlabel("unmet requests")
    save(fig, "07_regional_unmet_needs.png"); return {"cp": cp, "u": u}

# ---------- Three findings (computed) ----------
def findings(dc, pop, year):
    L = []; cur = dc[dc.data_year == year]; world = cur.total_population.sum()
    s = cur.sort_values("total_population", ascending=False).reset_index(drop=True); top = s.iloc[0]; sec = s.iloc[1]
    top3 = s.head(3).total_population.sum()
    L.append(("Finding 1 - Concentration of displacement among host countries",
        f"In {year}, {top.asylum_country} recorded the largest displaced population by country of asylum: {fmt(top.total_population)} people, "
        f"{100*top.total_population/world:.1f}% of the {fmt(world)} recorded worldwide in this dataset. The top three hosts together account for {100*top3/world:.1f}%. "
        f"The second-ranked country, {sec.asylum_country}, recorded {fmt(sec.total_population)}.",
        f"Geography: all countries of asylum; time: {year}. Query/chart: 01_displaced_population_by_country.png, analytics/answers/q1_top_host_countries.csv.",
        "Interpretation (not a statistical result): when displacement is concentrated in few countries, shocks to those countries' services affect a large share of displaced people."))
    gl = dc[dc.is_great_lakes == "Y"].pivot_table(index="data_year", columns="asylum_country", values="total_population", aggfunc="sum")
    y0 = max(y for y in gl.index if y <= year - 5) if any(y <= year - 5 for y in gl.index) else gl.index.min()
    chg = (gl.loc[year] - gl.loc[y0]).dropna().sort_values(); big = chg.index[-1] if chg.iloc[-1] > 0 else chg.index[0]
    pct = 100 * chg[big] / gl.loc[y0, big] if gl.loc[y0, big] else float("nan")
    L.append((f"Finding 2 - Change in displaced population, Great Lakes countries, {y0}-{year}",
        f"Between {y0} and {year}, {big} showed the largest absolute change among the focus countries: {fmt(gl.loc[y0, big])} to {fmt(gl.loc[year, big])} "
        f"({'+' if chg[big] >= 0 else ''}{fmt(chg[big])}; {pct:+.1f}%). Across the focus countries combined the figure moved from {fmt(gl.loc[y0].sum())} to {fmt(gl.loc[year].sum())}.",
        f"Geography: BDI, COD, KEN, RWA, SSD, TZA, UGA; time: {y0}-{year}. Chart: 02_population_trends_great_lakes.png, analytics/answers/q2_great_lakes_trend.csv.",
        "Interpretation: sustained growth signals a need to scale health and social services; decline may reflect returns, re-classification or data changes and should be checked against UNHCR metadata."))
    g = pop[(pop.data_year == year) & (pop.is_great_lakes == "Y") & pop.population_type.isin(DISPLACED_TYPES)]
    tt = g.groupby("population_type")["total_population"].sum(); gt = tt.sum()
    c = g.pivot_table(index="asylum_country", columns="population_type", values="total_population", aggfunc="sum").fillna(0)
    idp_c = c["IDP"].idxmax() if "IDP" in c and c["IDP"].max() > 0 else None
    ref_c = c["REF"].idxmax() if "REF" in c and c["REF"].max() > 0 else None
    comp = ", ".join(f"{TYPE_LABEL[k]} {100*tt.get(k,0)/gt:.1f}%" for k in DISPLACED_TYPES)
    L.append((f"Finding 3 - Composition of displacement in the Great Lakes focus countries, {year}",
        f"Across the focus countries the recorded displaced population of {fmt(gt)} splits as: {comp}. "
        + (f"The largest IDP population is recorded in {idp_c} ({fmt(c.loc[idp_c,'IDP'])}); " if idp_c else "")
        + (f"the largest refugee population in {ref_c} ({fmt(c.loc[ref_c,'REF'])})." if ref_c else ""),
        f"Geography: Great Lakes focus countries; time: {year}. Chart: 03_population_by_displacement_category.png.",
        "Interpretation: IDPs and refugees have different legal status and access routes to services, so health and social programmes need different targeting for each group."))
    out = ["# Three findings (generated by analysis.py from the loaded data)\n",
           "> Every number below is computed from the dataset loaded at run time. Interpretation lines are explanatory, not statistical findings.\n"]
    for t, stmt, ctx, sig in L: out += [f"## {t}\n", f"**Statement and statistics.** {stmt}\n", f"**Where/when and evidence.** {ctx}\n", f"**Humanitarian significance.** {sig}\n"]
    FINDINGS.write_text("\n".join(out)); print("wrote", FINDINGS)

def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--source", choices=["csv", "oracle"], default="csv"); a = ap.parse_args()
    data = load(a.source); pop = data["population"]; dc = displaced_by_country_year(pop); year = latest_complete_year(dc)
    print(f"Using latest year with broad coverage: {year}")
    top = q1_chart1(dc, year); q2_chart2(dc); chart3_categories(pop, year)
    world = dc.groupby("data_year")["total_population"].sum(); world.to_csv(AN / "q2_world_total_by_year.csv")
    glshare = dc[(dc.data_year == year) & (dc.is_great_lakes == "Y")].total_population.sum() / dc[dc.data_year == year].total_population.sum()
    pd.DataFrame({"year": [year], "great_lakes_share_of_world_displaced": [glshare]}).to_csv(AN / "q1_great_lakes_share.csv", index=False)
    findings(dc, pop, year)
    if data["ops"]: ops_charts(data["ops"])
    else: print("Operational charts 4-7 need Oracle views: run with --source oracle after pkg_synth.generate.")
if __name__ == "__main__": main()
