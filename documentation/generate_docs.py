#!/usr/bin/env python3
"""Parses database/tables/01_create_tables.sql and generates: data dictionary, relationships list, ERD (PNG/SVG/DOT)."""
import re, pathlib, subprocess, json
ROOT = pathlib.Path(__file__).resolve().parents[1]
ddl = (ROOT / "database/tables/01_create_tables.sql").read_text()
tables = {}
for m in re.finditer(r"CREATE TABLE (\w+) \((.*?)\n\);", ddl, re.S):
    name, body = m.group(1), m.group(2); cols, tcons = [], []
    for line in body.split("\n"):
        line = line.strip().rstrip(",")
        if not line or line.startswith("--"): continue
        if line.upper().startswith("CONSTRAINT"): tcons.append(line); continue
        cm = re.match(r"(\w+)\s+(\w+(?:\([\d,]+\))?)(.*)", line)
        if not cm: continue
        rest = cm.group(3); cons = []
        if "PRIMARY KEY" in rest: cons.append("PK")
        if "NOT NULL" in rest: cons.append("NOT NULL")
        if re.search(r"\bUNIQUE\b", rest): cons.append("UNIQUE")
        fk = re.search(r"REFERENCES (\w+)\((\w+)\)", rest)
        if fk: cons.append(f"FK -> {fk.group(1)}.{fk.group(2)}")
        ck = re.search(r"CHECK \((.*)\)(?:,|$)", rest)
        if ck: cons.append("CHECK " + ck.group(1)[:80])
        d = re.search(r"DEFAULT (\S+)", rest)
        cols.append({"name": cm.group(1), "type": cm.group(2), "cons": cons, "default": d.group(1) if d else "",
                     "fk": (fk.group(1), fk.group(2)) if fk else None, "pk": "PK" in cons})
    tables[name] = {"cols": cols, "tcons": tcons}
rels = [(t, c["name"], c["fk"][0], c["fk"][1]) for t, d in tables.items() for c in d["cols"] if c["fk"]]
for t, d in tables.items():                      # composite PK in role_permissions
    for tc in d["tcons"]:
        pk = re.search(r"PRIMARY KEY \(([^)]*)\)", tc)
        if pk:
            for cn in [x.strip() for x in pk.group(1).split(",")]:
                for c in d["cols"]:
                    if c["name"] == cn: c["pk"] = True
dd = ["# Data Dictionary\n", f"Generated from `database/tables/01_create_tables.sql`: **{len(tables)} tables**, **{len(rels)} foreign keys**.\n"]
for t, d in tables.items():
    dd += [f"\n## {t.upper()}\n", "| Column | Type | Default | Constraints |", "|---|---|---|---|"]
    for c in d["cols"]: dd.append(f"| {'**'+c['name']+'**' if c['pk'] else c['name']} | {c['type']} | {c['default']} | {'; '.join(c['cons']).replace('|','/')} |")
    if d["tcons"]: dd += ["", "Table constraints: " + " ; ".join(x.replace("|", "/") for x in d["tcons"])]
(ROOT / "documentation/data_dictionary.md").write_text("\n".join(dd))
rl = ["# Relationships (foreign keys)\n", "| Child table | Column | Parent table | Parent column | Cardinality |", "|---|---|---|---|---|"]
for ct, cc, pt, pc in rels: rl.append(f"| {ct} | {cc} | {pt} | {pc} | many {ct} : one {pt} |")
(ROOT / "documentation/relationships.md").write_text("\n".join(rl))
# ERD
groups = {"Security & reference": ["roles","permissions","role_permissions","users_account","user_sessions","system_settings","measurement_units","assistance_categories","countries","regions","organisations"],
          "Operations": ["service_locations","programmes","households","beneficiaries","medical_facilities","health_needs","medical_referrals","assistance_requests","assistance_distributions","humanitarian_activities"],
          "Audit & alerts": ["audit_log","notifications"], "Real data pipeline (UNHCR)": ["data_batches","stg_unhcr_population","unhcr_population","rejected_records"]}
col = {"Security & reference": "#dbe9f4", "Operations": "#e3f1df", "Audit & alerts": "#fbe8d3", "Real data pipeline (UNHCR)": "#efe3f5"}
dot = ['digraph ERD {', 'rankdir=LR; fontname="Helvetica"; node [shape=plain fontname="Helvetica" fontsize=9]; edge [color="#555555" arrowsize=0.6];', 'splines=true; nodesep=0.35; ranksep=0.9; concentrate=true;']
for gi, (g, ts) in enumerate(groups.items()):
    dot.append(f'subgraph cluster_{gi} {{ label="{g}"; style=rounded; color="#999999"; fontsize=12;')
    for t in ts:
        rows = "".join(f'<TR><TD ALIGN="LEFT" PORT="{c["name"]}">{"<B>PK </B>" if c["pk"] else ("<I>FK </I>" if c["fk"] else "")}{c["name"]} <FONT COLOR="#666666">{c["type"]}</FONT></TD></TR>' for c in tables[t]["cols"])
        dot.append(f'{t} [label=<<TABLE BORDER="1" CELLBORDER="0" CELLSPACING="0" BGCOLOR="{col[g]}"><TR><TD BGCOLOR="#1f3b4d"><FONT COLOR="white"><B>{t.upper()}</B></FONT></TD></TR>{rows}</TABLE>>];')
    dot.append("}")
for ct, cc, pt, pc in rels: dot.append(f'{ct} -> {pt} [label="{cc}" fontsize=7 arrowhead=crow arrowtail=none dir=forward];')
dot.append("}")
(ROOT / "documentation/diagrams/erd.dot").write_text("\n".join(dot))
for fmt in ("png", "svg"):
    subprocess.run(["dot", f"-T{fmt}", "-Gdpi=130", str(ROOT / "documentation/diagrams/erd.dot"), "-o", str(ROOT / f"documentation/diagrams/erd.{fmt}")], check=True)
print(json.dumps({"tables": len(tables), "foreign_keys": len(rels)}))
