"""Shared configuration. Override with environment variables (never hard-code passwords in Git)."""
import os, pathlib
ROOT = pathlib.Path(__file__).resolve().parents[1]
RAW_DIR, PROCESSED_DIR, REJECTED_DIR = ROOT/"data"/"raw", ROOT/"data"/"processed", ROOT/"data"/"rejected"
REPORT_DIR = ROOT/"data_processing"/"reports"
DSN = os.getenv("HCA_DSN", "localhost:1521/xepdb1")
OWNER_USER, OWNER_PASSWORD = os.getenv("HCA_OWNER_USER", "hca_owner"), os.getenv("HCA_OWNER_PASSWORD", "")
UNHCR_API = "https://api.unhcr.org/population/v1/population/"
UNHCR_LICENCE = "UNHCR Refugee Data Finder terms (CC BY 4.0 per UNHCR; confirm on retrieval date)"
# canonical staging fields (UNHCR API names) in the order used everywhere
FIELDS = ["year","coa_name","coa_iso","coo_name","coo_iso","refugees","asylum_seekers","returned_refugees",
          "idps","returned_idps","stateless","ooc","oip","hst"]
FIGURE_FIELDS = ["refugees","asylum_seekers","returned_refugees","idps","returned_idps","stateless","ooc","oip","hst"]
TYPE_CODES = dict(zip(FIGURE_FIELDS, ["REF","ASY","RET_REF","IDP","RET_IDP","STA","OOC","OIP","HST"]))
def connect(user=None, password=None):
    import oracledb
    return oracledb.connect(user=user or OWNER_USER, password=password if password is not None else OWNER_PASSWORD, dsn=DSN)
