"""Loads analytical data either from Oracle approved views (preferred) or from the processed CSV.
Standardised UNHCR frame columns: data_year, asylum_iso3, asylum_country, is_great_lakes, population_type, total_population."""
import os, pathlib, sys
import pandas as pd
ROOT = pathlib.Path(__file__).resolve().parents[2]
GREAT_LAKES = ["BDI", "COD", "KEN", "RWA", "SSD", "TZA", "UGA"]
DISPLACED_TYPES = ["REF", "ASY", "IDP", "OIP"]      # definition of "displaced" used everywhere
TYPE_LABEL = {"REF": "Refugees", "ASY": "Asylum-seekers", "RET_REF": "Returned refugees", "IDP": "IDPs", "RET_IDP": "Returned IDPs",
              "STA": "Stateless", "OOC": "Others of concern", "OIP": "Other in need of protection", "HST": "Host community"}

def from_csv(path=None):
    path = pathlib.Path(path or ROOT / "data" / "processed" / "unhcr_population_clean.csv")
    if not path.exists(): raise SystemExit(f"{path} not found. Run data_processing/run_pipeline.py first.")
    d = pd.read_csv(path)
    by_type = (d.groupby(["data_year", "coa_iso", "coa_name", "population_type"], as_index=False)["population_value"].sum()
                 .rename(columns={"coa_iso": "asylum_iso3", "coa_name": "asylum_country", "population_value": "total_population"}))
    by_type["is_great_lakes"] = by_type["asylum_iso3"].isin(GREAT_LAKES).map({True: "Y", False: "N"})
    origin = (d[d.population_type.isin(DISPLACED_TYPES)].groupby(["data_year", "coa_iso", "coa_name", "coo_iso", "coo_name"], as_index=False)
                ["population_value"].sum().rename(columns={"coa_iso": "asylum_iso3", "coa_name": "asylum_country", "coo_iso": "origin_iso3",
                "coo_name": "origin_country", "population_value": "total_population"}))
    return {"population": by_type, "origin": origin, "ops": None}

def from_oracle():
    import oracledb
    conn = oracledb.connect(user=os.getenv("HCA_APP_USER", "hca_app"), password=os.environ["HCA_APP_PASSWORD"], dsn=os.getenv("HCA_DSN", "localhost:1521/FREEPDB1"))
    cur = conn.cursor()
    cur.execute("ALTER SESSION SET CURRENT_SCHEMA = HCA_OWNER")   # views and packages belong to HCA_OWNER
    tok, role, name = cur.var(str), cur.var(str), cur.var(str)
    cur.callproc("pkg_session.login", [os.getenv("HCA_ANALYST_USER", "analyst1"), os.environ["HCA_ANALYST_PASSWORD"], tok, role, name])
    def q(sql):
        cur.execute(sql); cols = [c[0].lower() for c in cur.description]
        return pd.DataFrame(cur.fetchall(), columns=cols)
    out = {"population": q("SELECT * FROM v_an_population_by_type"), "origin": q("SELECT * FROM v_an_origin_by_asylum"),
           "ops": {k: q(f"SELECT * FROM {v}") for k, v in {"requests": "v_an_requests_summary", "activities": "v_an_activities_summary",
                   "unmet": "v_an_unmet_by_region", "needs": "v_an_location_needs"}.items()}}
    for df in (out["population"], out["origin"]):
        df["total_population"] = df["total_population"].astype(float)
    return out

def load(source):
    return from_oracle() if source == "oracle" else from_csv()

def displaced_by_country_year(pop):
    d = pop[pop.population_type.isin(DISPLACED_TYPES)]
    return d.groupby(["data_year", "asylum_iso3", "asylum_country", "is_great_lakes"], as_index=False)["total_population"].sum()
