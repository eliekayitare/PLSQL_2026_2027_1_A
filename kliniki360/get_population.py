"""
Kliniki360 - get_population.py

Downloads yearly population (World Bank indicator SP.POP.TOTL, "Population, total")
for the 49 Kliniki360 countries that have a World Bank code, and saves it as
population.csv, exactly as the World Bank returns it (missing values stay empty).
Cleaning happens in PL/SQL (15_population_forecast.sql).

Zanzibar has no World Bank code (its population is counted inside Tanzania),
so it has no population data.
"""

import csv
import json

COUNTRIES = [
    "AGO", "BEN", "BWA", "BFA", "BDI", "CMR", "CPV", "CAF", "TCD", "COM", "COG", "CIV", "COD",
    "DJI", "GNQ", "ERI", "ETH", "GAB", "GMB", "GHA", "GIN", "GNB", "KEN", "LSO", "LBR", "MDG",
    "MWI", "MLI", "MRT", "MUS", "MOZ", "NAM", "NER", "NGA", "RWA", "STP", "SEN", "SYC", "SLE",
    "SOM", "ZAF", "SSD", "SDN", "TZA", "TGO", "UGA", "ZMB", "ZWE", "SWZ",
]
URL = ("https://api.worldbank.org/v2/country/{codes}/indicator/SP.POP.TOTL"
       "?format=json&date=2000:2025&per_page=5000")


def download(url):
    try:
        import requests            # installed with Streamlit, includes up-to-date certificates
        resp = requests.get(url, timeout=60)
        resp.raise_for_status()
        return resp.json()
    except ImportError:
        from urllib.request import urlopen
        with urlopen(url, timeout=60) as resp:
            return json.loads(resp.read().decode("utf-8"))


def main():
    data = download(URL.format(codes=";".join(COUNTRIES)))
    if not isinstance(data, list) or len(data) < 2 or data[1] is None:
        raise SystemExit(f"Unexpected answer from the World Bank: {str(data)[:300]}")

    rows = data[1]
    with open("population.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["iso3", "country_name", "year", "population"])
        for r in rows:
            w.writerow([r.get("countryiso3code"), r["country"]["value"], r.get("date"),
                        "" if r.get("value") is None else r["value"]])

    years = sorted({r.get("date") for r in rows})
    missing = sum(1 for r in rows if r.get("value") is None)
    print(f"Saved population.csv: {len(rows)} rows, {len({r.get('countryiso3code') for r in rows})} countries, "
          f"years {years[0]}-{years[-1]}, {missing} missing values.")


if __name__ == "__main__":
    main()
