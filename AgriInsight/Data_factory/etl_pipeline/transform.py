"""TRANSFORM: reshape the raw section files into the 10 staging entities.

Main steps
1. clean     – trim text, turn blanks and Stata '.' into NULL.
2. build     – one function per entity: select, join, union and unpivot columns.
3. normalise – standardise packed multi-select answers to comma-separated codes.
4. conform   – cast every column to the type in the target schema and order the columns.

Rows are never dropped silently: anything that cannot be converted is set to NULL and
reported as an exception by the caller.
"""
import logging
import re

import numpy as np
import pandas as pd

from .schema import BY_NAME

log = logging.getLogger(__name__)
GEO_REPEATS = {"clust", "province", "district", "weight", "Cluster_ID"}   # kept in HOUSEHOLD only
PLOT_KEY = ["hhid", "Season", "s2q1"]


# ---------------------------------------------------------------- 1. clean
def clean(df: pd.DataFrame) -> pd.DataFrame:
    df = df.copy()
    for c in df.columns:
        if df[c].dtype == object or pd.api.types.is_string_dtype(df[c]):
            s = df[c].map(lambda v: v.strip() if isinstance(v, str) else v)
            df[c] = s.replace({"": np.nan, ".": np.nan})
    return df


def _drop_repeats(df, keep=()):
    return df[[c for c in df.columns if c not in GEO_REPEATS or c in keep]]


# ---------------------------------------------------------------- 2. build
def build_household(S):
    s0 = S["s0"].copy()
    hh2 = (S["s2"].sort_values(PLOT_KEY)
           .groupby("hhid")[["quintile", "pov_jan", "epov_jan", "total_agr_land"]].first().reset_index())
    return s0.merge(hh2, on="hhid", how="left")


def build_member(S):
    return _drop_repeats(S["s1"])


def build_sustainable(S):
    return _drop_repeats(S["s8"])


def build_extension(S):
    return _drop_repeats(S["s6"])


def build_tool(S):
    t = _drop_repeats(S["s7"]).copy()
    t.insert(1, "tool_record_id", t.groupby("hhid", sort=False).cumcount() + 1)
    return t


def build_plot(S):
    """PLOT = union of Section 2 plots (mainly Season A, incl. non-cropped land) and
    Section 3–4 plots (cropped plots, Seasons A, B, C)."""
    s2, s34 = S["s2"], S["s34"]
    tenure = ["s2q2", "s2q2a", "s2q3", "s2q4", "s2q5", "s2q6", "s2q7", "s2q8", "s2q9"]
    a = s2[PLOT_KEY + tenure + ["weight"]].rename(columns={"weight": "w2", "s2q2": "area2"})
    b = s34[PLOT_KEY + ["s2q2", "s3_q3", "weight"]].rename(columns={"weight": "w3", "s2q2": "area3"})
    p = a.merge(b, on=PLOT_KEY, how="outer", indicator="_src")
    p["s2q2"] = p["area2"].combine_first(p["area3"])
    p["plot_weight"] = p["w3"].combine_first(p["w2"])
    p["_src"] = p["_src"].map({"left_only": "Sec2 only", "right_only": "Sec3-4 only", "both": "both"})
    return p


def crop_var(attr: str, n: int) -> str:
    """Raw Section 3 column for design attribute `attr` in crop group n (1–7)."""
    special = {"s3_q4": "s3_q4_{n}", "s3q4_o": "s3q4_o{n}", "s3_q4a": "s3_q4_{n}a", "s3_q4b": "s3_q4_{n}b",
               "s3_q7a": "s3_q7_{n}a", "s3_q7b": "s3_q7_{n}b", "s3q10": "s3q10_{n}", "s3q10_o": "s3q10_o{n}",
               "s3_q17_o": "s3_q17_o_{n}", "s3q18_3": "s3q18_3_{n}", "s3q19_3": "s3q19_3_{n}",
               "s2q23": "s2q23_{n}", "s3_q21": "s3_q21_1_{n}", "s3_q21_o": "s3_q21_1_o{n}"}
    v = special.get(attr, attr + "_{n}").format(n=n)
    return "ss3_q21_1_2" if v == "s3_q21_1_2" else v      # typo in the source file


def group_var(attr: str, n: int) -> str:
    """Raw Section 4 column for a fertilizer/pesticide attribute in group n (1–4)."""
    if n == 1:
        return attr
    return attr[:-2] + f"_o{n}" if attr.endswith("_o") else f"{attr}_{n}"


def _unpivot(df, attrs, seq_name, groups, var_fn, presence_attr):
    parts = []
    for n in groups:
        cols = {var_fn(a, n): a for a in attrs}
        part = df[PLOT_KEY + list(cols)].rename(columns=cols)
        part = part[part[presence_attr].notna()].copy()
        part.insert(3, seq_name, n)
        parts.append(part)
    out = pd.concat(parts, ignore_index=True)
    return out.sort_values(PLOT_KEY + [seq_name]).reset_index(drop=True)


def _attrs(entity, skip):
    return [c["name"] for c in BY_NAME[entity]["columns"] if c["name"] not in skip]


def build_crop(S):
    attrs = _attrs("PLOT_CROP", PLOT_KEY + ["crop_seq_no"])
    return _unpivot(S["s34"], attrs, "crop_seq_no", range(1, 8), crop_var, "s3_q4")


def build_input_practice(S):
    return S["s34"][_attrs("PLOT_INPUT_PRACTICE", [])].copy()


def build_fertilizer(S):
    attrs = _attrs("PLOT_INORGANIC_FERTILIZER", PLOT_KEY + ["fertilizer_seq_no"])
    return _unpivot(S["s34"], attrs, "fertilizer_seq_no", range(1, 5), group_var, "s4_q6")


def build_pesticide(S):
    attrs = _attrs("PLOT_PESTICIDE", PLOT_KEY + ["pesticide_seq_no"])
    return _unpivot(S["s34"], attrs, "pesticide_seq_no", range(1, 5), group_var, "s4_q13")


BUILDERS = {
    "HOUSEHOLD": build_household, "HOUSEHOLD_MEMBER": build_member,
    "SUSTAINABLE_AGRICULTURE": build_sustainable, "EXTENSION_PROGRAMME": build_extension,
    "AGRICULTURAL_TOOL": build_tool, "PLOT": build_plot, "PLOT_CROP": build_crop,
    "PLOT_INPUT_PRACTICE": build_input_practice, "PLOT_INORGANIC_FERTILIZER": build_fertilizer,
    "PLOT_PESTICIDE": build_pesticide,
}


# ---------------------------------------------------------------- 3. normalise packed answers
def packed_kind(col: dict):
    c = col["constraints"]
    if "packed" not in c:
        return None
    if "member" in c:
        return "member"
    if "letter" in c:
        return "letter"
    return "digit"


def normalise_packed(value, kind):
    """'0102' or '102' -> '01,02'; '123' -> '1,2,3'; 'AEI' -> 'A,E,I'. Returns (new, ok)."""
    if value is None or (isinstance(value, float) and np.isnan(value)) or value is pd.NA:
        return np.nan, True
    s = re.sub(r"[\s,;]", "", str(value))
    if s.endswith(".0"):
        s = s[:-2]
    if kind == "member":
        if not s.isdigit():
            return value, False
        if len(s) % 2:                    # leading zero lost in the source, e.g. '102' = 01,02
            s = "0" + s
        toks = [s[i:i + 2] for i in range(0, len(s), 2)]
    elif kind == "letter":
        if not s.isalpha():
            return value, False
        toks = list(s.upper())
    else:
        if not s.isdigit():
            return value, False
        toks = list(s)
    return ",".join(toks), True


# ---------------------------------------------------------------- 4. conform
def conform(entity: str, df: pd.DataFrame, exceptions: list) -> pd.DataFrame:
    spec = BY_NAME[entity]
    out = pd.DataFrame(index=df.index)
    pk = spec["primary_key"]
    for col in spec["columns"]:
        name, t = col["name"], col["sql_type"].upper()
        if name not in df.columns:
            raise KeyError(f"{entity}: column {name} missing after build")
        s = df[name]
        kind = packed_kind(col)
        if kind:
            res = s.map(lambda v: normalise_packed(v, kind))
            bad = ~res.map(lambda r: r[1])
            for i in s[bad].index:
                exceptions.append(_exc(entity, df, pk, i, "PACKED_FORMAT", "WARNING", name, s[i],
                                       f"cannot split packed {kind} codes; value kept as is"))
            out[name] = res.map(lambda r: r[0]).astype("string")
        elif t.startswith(("INT", "BIGINT", "SMALLINT")):
            num = pd.to_numeric(s, errors="coerce")
            bad = (s.notna() & num.isna()) | (num.notna() & (num.round() != num))
            for i in s[bad].index:
                exceptions.append(_exc(entity, df, pk, i, "TYPE_INT", "ERROR", name, s[i],
                                       f"not a whole number; set to NULL"))
            num[bad] = np.nan
            out[name] = num.round().astype("Int64")
        elif t.startswith("DECIMAL"):
            num = pd.to_numeric(s, errors="coerce")
            bad = s.notna() & num.isna()
            for i in s[bad].index:
                exceptions.append(_exc(entity, df, pk, i, "TYPE_DECIMAL", "ERROR", name, s[i],
                                       "not a number; set to NULL"))
            scale = int(re.search(r",(\d+)\)", t).group(1)) if "," in t else 6
            out[name] = num.round(scale).astype("Float64")
        else:
            m = re.search(r"\((\d+)\)", t)
            txt = s.map(lambda v: v if pd.isna(v) else str(v)).astype("string")
            if m:
                too_long = txt.str.len() > int(m.group(1))
                for i in txt[too_long.fillna(False)].index:
                    exceptions.append(_exc(entity, df, pk, i, "TEXT_LENGTH", "WARNING", name, txt[i],
                                           f"longer than {m.group(1)} characters; truncated"))
                txt = txt.str.slice(0, int(m.group(1)))
            out[name] = txt
    return out.reset_index(drop=True)


def _exc(entity, df, pk, i, rule, sev, col, value, msg):
    key = ";".join(f"{k}={_fmt(df.at[i, k])}" for k in pk if k in df.columns)
    return dict(entity=entity, rule_id=rule, severity=sev, record_key=key, column=col,
                value=None if pd.isna(value) else str(value), message=msg)


def _fmt(v):
    try:
        return str(int(v)) if float(v).is_integer() else str(v)
    except (TypeError, ValueError):
        return str(v)


def transform(sources: dict, exceptions: list) -> dict:
    S = {k: clean(src.df) for k, src in sources.items()}
    staged, lineage = {}, {}
    for entity, fn in BUILDERS.items():
        raw = fn(S)
        if "_src" in raw.columns:
            lineage[entity] = raw[PLOT_KEY + ["_src"]].copy()
        staged[entity] = conform(entity, raw, exceptions)
        log.info("Transformed %-26s %7d rows x %3d cols", entity, *staged[entity].shape)
    return staged, lineage
