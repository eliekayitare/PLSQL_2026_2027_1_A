"""LOAD PREPARATION: write the staging area.

Writes, into the output folder:
  NN_<entity>.csv            one load-ready file per entity, numbered in load order
  ref_codebook.csv           every code and label found in the Stata value labels
  ref_data_dictionary.csv    target column definitions (type, key, constraints, source)
  dq_exceptions.csv          every validation finding
  dq_plot_lineage.csv        which source file(s) each plot came from
  etl_manifest.json          file hashes, row counts, load order, run summary
  etl_report.md              human-readable run summary

CSV conventions: UTF-8, comma-separated, header row, '.' decimal point, no thousands
separator, empty field = NULL, text quoted only when needed.
"""
import csv
import hashlib
import json
import platform
from datetime import datetime, timezone
from pathlib import Path

import numpy as np
import pandas as pd

from .schema import ENTITIES


def _fmt_float(x):
    if pd.isna(x):
        return ""
    return np.format_float_positional(float(x), trim="-")


def write_csv(df: pd.DataFrame, path: Path):
    out = df.copy()
    for c in out.columns:
        if pd.api.types.is_float_dtype(out[c]):
            out[c] = out[c].map(_fmt_float)
    out.to_csv(path, index=False, encoding="utf-8", na_rep="", quoting=csv.QUOTE_MINIMAL, lineterminator="\n")


def sha256(path: Path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write_staging(out_dir: Path, staged, lineage, sources, exceptions, started, rejected=None):
    out_dir.mkdir(parents=True, exist_ok=True)
    files = []
    for e in ENTITIES:
        p = out_dir / e["file"]
        write_csv(staged[e["entity"]], p)
        files.append(dict(load_order=e["load_order"], entity=e["entity"], file=p.name,
                          rows=len(staged[e["entity"]]), columns=staged[e["entity"]].shape[1],
                          primary_key=e["primary_key"], parents=e["parents"], sha256=sha256(p)))

    rejected = rejected or {}
    rej_dir = out_dir / "rejected"
    if rejected:
        rej_dir.mkdir(exist_ok=True)
    for f in rej_dir.glob("*.csv") if rej_dir.exists() else []:
        f.unlink()
    rej_files = []
    for e in ENTITIES:
        if e["entity"] in rejected:
            p = rej_dir / e["file"].replace(".csv", "_rejected.csv")
            write_csv(rejected[e["entity"]], p)
            rej_files.append(dict(entity=e["entity"], file=f"rejected/{p.name}", rows=len(rejected[e["entity"]])))

    # codebook from Stata value labels
    rows = []
    for src in sources.values():
        for var, vl in src.value_labels.items():
            for code, label in vl.items():
                rows.append(dict(source_file=src.path.name, variable=var,
                                 question=src.variable_labels.get(var) or "", code=_fmt_float(code), label=label))
    write_csv(pd.DataFrame(rows), out_dir / "ref_codebook.csv")

    # data dictionary
    dd = [dict(load_order=e["load_order"], entity=e["entity"], file=e["file"], position=i, column=c["name"],
               sql_type=c["sql_type"], key=c["key"], constraints=c["constraints"], description=c["description"],
               source=c["source"]) for e in ENTITIES for i, c in enumerate(e["columns"], 1)]
    write_csv(pd.DataFrame(dd), out_dir / "ref_data_dictionary.csv")

    exc = pd.DataFrame(exceptions, columns=["entity", "rule_id", "severity", "record_key", "column", "value", "message"])
    write_csv(exc, out_dir / "dq_exceptions.csv")
    if "PLOT" in lineage:
        lin = lineage["PLOT"].rename(columns={"_src": "source_files"})
        write_csv(lin, out_dir / "dq_plot_lineage.csv")

    summary = (exc.groupby(["severity", "entity", "rule_id", "column"]).size().rename("count").reset_index()
               .sort_values(["severity", "count"], ascending=[True, False]))
    manifest = dict(
        pipeline="AHS 2024 staging ETL", run_started_utc=started, run_finished_utc=datetime.now(timezone.utc).isoformat(timespec="seconds"),
        python=platform.python_version(), pandas=pd.__version__,
        csv_format=dict(encoding="utf-8", delimiter=",", header=True, null="empty field", decimal=".",
                        packed_multiselect="comma-separated codes, e.g. '01,02' or 'A,E,I'"),
        sources=[dict(key=s.key, file=s.path.name, rows=int(s.df.shape[0]), columns=int(s.df.shape[1]),
                      encoding=s.encoding, sha256=s.sha256) for s in sources.values()],
        outputs=files,
        rejected=rej_files,
        exceptions=dict(total=len(exc), errors=int((exc.severity == "ERROR").sum()),
                        warnings=int((exc.severity == "WARNING").sum())),
        ready_to_load=True,   # ERROR rows are removed to rejected/, so staging files are load-safe
    )
    (out_dir / "etl_manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    write_report(out_dir, manifest, summary, lineage)
    return manifest, summary


def write_report(out_dir, m, summary, lineage):
    L = ["# AHS 2024 staging ETL — run report", "",
         f"Run: {m['run_started_utc']} → {m['run_finished_utc']} (UTC)", "",
         f"**Staging files are load-ready.** {m['exceptions']['errors']} ERROR findings "
         f"(rows moved to rejected/), {m['exceptions']['warnings']} WARNING findings (rows kept, flagged).", "",
         "## Sources", "", "| File | Rows | Cols | Encoding |", "|---|---:|---:|---|"]
    L += [f"| {s['file']} | {s['rows']:,} | {s['columns']} | {s['encoding']} |" for s in m["sources"]]
    L += ["", "## Staging files (load in this order)", "", "| # | File | Rows | Cols | Primary key | Parent(s) |",
          "|---:|---|---:|---:|---|---|"]
    L += [f"| {f['load_order']} | {f['file']} | {f['rows']:,} | {f['columns']} | {', '.join(f['primary_key'])} | "
          f"{', '.join(f['parents']) or '—'} |" for f in m["outputs"]]
    if m["rejected"]:
        L += ["", "## Rejected rows (not in staging files)", "", "| Entity | File | Rows |", "|---|---|---:|"]
        L += [f"| {r['entity']} | {r['file']} | {r['rows']:,} |" for r in m["rejected"]]
    if "PLOT" in lineage:
        vc = lineage["PLOT"]["_src"].value_counts()
        L += ["", "## Plot sources", "", "PLOT is the union of Section 2 and Section 3–4 plot-seasons:", ""]
        L += [f"- {k}: {v:,}" for k, v in vc.items()]
    L += ["", "## Data-quality findings", "", "| Severity | Entity | Rule | Column | Count |", "|---|---|---|---|---:|"]
    L += [f"| {r.severity} | {r.entity} | {r.rule_id} | {r.column} | {r['count']:,} |" for _, r in summary.iterrows()]
    (out_dir / "etl_report.md").write_text("\n".join(L) + "\n", encoding="utf-8")
