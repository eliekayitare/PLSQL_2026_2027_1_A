#!/usr/bin/env python3
"""Generate the Oracle DDL for the AHS 2024 staging schema from ahs_etl/schema.py.

Re-run this if the design (schema.py) changes:  python oracle/generate_sql.py
Writes oracle/sql/02_staging_tables.sql and oracle/sql/04_views.sql.
"""
import importlib.util
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCHEMA_PATH = ROOT / "ahs_etl" / "schema.py"

schema_spec = importlib.util.spec_from_file_location("ahs_etl_schema", SCHEMA_PATH)
if schema_spec is None or schema_spec.loader is None:
    raise RuntimeError(f"Cannot load schema module from {SCHEMA_PATH}")
schema_module = importlib.util.module_from_spec(schema_spec)
schema_spec.loader.exec_module(schema_module)
ENTITIES = schema_module.ENTITIES
BY_NAME = schema_module.BY_NAME

OUT = ROOT / "oracle" / "sql"
ABBR = {"HOUSEHOLD": "HH", "HOUSEHOLD_MEMBER": "MEM", "SUSTAINABLE_AGRICULTURE": "SUS",
        "EXTENSION_PROGRAMME": "EXT", "AGRICULTURAL_TOOL": "TOOL", "PLOT": "PLOT", "PLOT_CROP": "CROP",
        "PLOT_INPUT_PRACTICE": "IPP", "PLOT_INORGANIC_FERTILIZER": "FERT", "PLOT_PESTICIDE": "PEST"}


def ora_type(t: str) -> str:
    t = t.upper()
    if t.startswith("BIGINT"):
        return "NUMBER(19)"
    if t.startswith("SMALLINT"):
        return "NUMBER(5)"
    if t.startswith("INT"):
        return "NUMBER(10)"
    m = re.match(r"DECIMAL\((\d+),(\d+)\)", t)
    if m:
        return f"NUMBER({m.group(1)},{m.group(2)})"
    m = re.match(r"VARCHAR\((\d+)\)", t)
    if m:
        return f"VARCHAR2({m.group(1)} CHAR)"
    raise ValueError(t)


def table(e):
    return "STG_" + e["entity"]


def esc(s):
    return s.replace("'", "''")


def staging_tables():
    L = ["-- =====================================================================",
         "-- 02_staging_tables.sql  –  AHS 2024 staging tables (generated)",
         "-- Run as AHS_STG after 01_control_tables.sql.",
         "-- Every table keeps the history of all loads: rows are identified by",
         "-- LOAD_ID (the load batch) + the survey key, and carry LOADED_AT.",
         "-- Foreign keys include LOAD_ID, so parents and children always come",
         "-- from the same batch. Deleting a batch in ETL_LOAD_BATCH cascades.",
         "-- =====================================================================", ""]
    for e in ENTITIES:
        t, a = table(e), ABBR[e["entity"]]
        pk = e["primary_key"]
        L.append(f"PROMPT Creating {t}")
        L.append(f"CREATE TABLE {t} (")
        L.append("    LOAD_ID      NUMBER(10)   NOT NULL,")
        L.append("    SRC_ROW_NUM  NUMBER(10),")
        L.append("    LOADED_AT    TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,")
        for c in e["columns"]:
            nn = " NOT NULL" if c["name"] in pk else ""
            L.append(f"    {c['name'].upper():<18} {ora_type(c['sql_type'])}{nn},")
        L.append(f"    CONSTRAINT PK_STG_{a} PRIMARY KEY (LOAD_ID, {', '.join(k.upper() for k in pk)}),")
        L.append(f"    CONSTRAINT FK_STG_{a}_BATCH FOREIGN KEY (LOAD_ID)")
        L.append("        REFERENCES ETL_LOAD_BATCH (LOAD_ID) ON DELETE CASCADE" + ("," if e["parents"] else ""))
        for i, p in enumerate(e["parents"]):
            ppk = BY_NAME[p]["primary_key"]
            cols = ", ".join(["LOAD_ID"] + [k.upper() for k in ppk])
            last = i == len(e["parents"]) - 1
            L.append(f"    CONSTRAINT FK_STG_{a}_{ABBR[p]} FOREIGN KEY ({cols})")
            L.append(f"        REFERENCES STG_{p} ({cols}) ON DELETE CASCADE" + ("" if last else ","))
        L.append(");")
        L.append(f"COMMENT ON TABLE {t} IS '{esc(e['description'][:3900])} Source: {esc(e['section'])}.';")
        L.append(f"COMMENT ON COLUMN {t}.LOAD_ID IS 'Load batch (ETL_LOAD_BATCH.LOAD_ID)';")
        L.append(f"COMMENT ON COLUMN {t}.SRC_ROW_NUM IS 'Row number in the staging CSV (1 = first data row); filled by the Python loader, NULL when imported with the SQL Developer wizard';")
        L.append(f"COMMENT ON COLUMN {t}.LOADED_AT IS 'Time the row was inserted into Oracle';")
        for c in e["columns"]:
            txt = f"{c['description']} | {c['sql_type']} | {c['constraints']}"
            L.append(f"COMMENT ON COLUMN {t}.{c['name'].upper()} IS '{esc(txt[:3900])}';")
        # batch-stamping trigger
        L += [f"CREATE OR REPLACE TRIGGER TRG_STG_{a}_BI",
              f"FOR INSERT ON {t}",
              "COMPOUND TRIGGER",
              "    v_open NUMBER;",
              "    BEFORE STATEMENT IS",
              "    BEGIN",
              "        v_open := AHS_STG_CTL.CURRENT_LOAD_ID;",
              "    END BEFORE STATEMENT;",
              "    BEFORE EACH ROW IS",
              "    BEGIN",
              "        IF v_open IS NULL THEN",
              "            RAISE_APPLICATION_ERROR(-20010, 'No open load batch. Run AHS_STG_CTL.BEGIN_BATCH first.');",
              "        END IF;",
              "        IF :NEW.LOAD_ID IS NULL THEN",
              "            :NEW.LOAD_ID := v_open;",
              "        ELSIF :NEW.LOAD_ID <> v_open THEN",
              "            RAISE_APPLICATION_ERROR(-20011, 'Batch ' || :NEW.LOAD_ID || ' is closed; rows can only be added to batch ' || v_open || '.');",
              "        END IF;",
              "        :NEW.LOADED_AT := SYSTIMESTAMP;",
              "    END BEFORE EACH ROW;",
              f"END TRG_STG_{a}_BI;",
              "/", ""]
    return "\n".join(L) + "\n"


def views():
    L = ["-- =====================================================================",
         "-- 04_views.sql  –  convenience views (generated)",
         "-- V_<ENTITY>_LATEST shows the most recent VERIFIED batch only.",
         "-- =====================================================================", "",
         "CREATE OR REPLACE VIEW V_LATEST_VERIFIED_BATCH AS",
         "SELECT * FROM ETL_LOAD_BATCH",
         "WHERE LOAD_ID = (SELECT MAX(LOAD_ID) FROM ETL_LOAD_BATCH WHERE STATUS = 'VERIFIED');", "",
         "CREATE OR REPLACE VIEW V_BATCH_SUMMARY AS",
         "SELECT b.LOAD_ID, b.BATCH_LABEL, b.STATUS, b.LOAD_STARTED_AT, b.LOAD_FINISHED_AT,",
         "       b.ETL_RUN_STARTED_UTC, b.LOADED_BY,",
         "       COUNT(f.FILE_NAME)                                    AS FILES,",
         "       SUM(f.LOADED_ROWS)                                    AS ROWS_LOADED,",
         "       SUM(CASE WHEN f.STATUS = 'MISMATCH' THEN 1 ELSE 0 END) AS FILES_MISMATCHED",
         "FROM ETL_LOAD_BATCH b LEFT JOIN ETL_LOAD_FILE f ON f.LOAD_ID = b.LOAD_ID",
         "GROUP BY b.LOAD_ID, b.BATCH_LABEL, b.STATUS, b.LOAD_STARTED_AT, b.LOAD_FINISHED_AT,",
         "         b.ETL_RUN_STARTED_UTC, b.LOADED_BY;", ""]
    for e in ENTITIES + [{"entity": x} for x in ["CODEBOOK", "DATA_DICTIONARY", "DQ_EXCEPTION", "PLOT_LINEAGE"]]:
        t = "STG_" + e["entity"]
        L += [f"CREATE OR REPLACE VIEW V_{e['entity']}_LATEST AS",
              f"SELECT t.* FROM {t} t",
              "WHERE t.LOAD_ID = (SELECT MAX(LOAD_ID) FROM ETL_LOAD_BATCH WHERE STATUS = 'VERIFIED');", ""]
    return "\n".join(L) + "\n"


def file_map():
    """entity -> (table, csv file) used by the control package and the loader."""
    m = [(e["entity"], table(e), e["file"], e["load_order"]) for e in ENTITIES]
    m += [("CODEBOOK", "STG_CODEBOOK", "ref_codebook.csv", 11),
          ("DATA_DICTIONARY", "STG_DATA_DICTIONARY", "ref_data_dictionary.csv", 12),
          ("DQ_EXCEPTION", "STG_DQ_EXCEPTION", "dq_exceptions.csv", 13),
          ("PLOT_LINEAGE", "STG_PLOT_LINEAGE", "dq_plot_lineage.csv", 14)]
    return m


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "02_staging_tables.sql").write_text(staging_tables(), encoding="utf-8")
    (OUT / "04_views.sql").write_text(views(), encoding="utf-8")
    print("written:", *(p.name for p in sorted(OUT.glob("0[24]_*.sql"))))
    print("FILE_MAP =", file_map())
