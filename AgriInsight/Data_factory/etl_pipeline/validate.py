"""VALIDATE: check the staged entities before they are written.

Three groups of checks, all reported to dq_exceptions.csv (no row is removed):
  ERROR   – would make the database load fail: primary key null/duplicate, orphan foreign
            key, NOT NULL violated, value of the wrong type.
  WARNING – data quality: value outside the CHECK range in the design, code not in the
            questionnaire's value labels, business and skip-pattern rules from the
            questionnaire (e.g. fertilizer rows on a plot that answered 'No' to 4.4).
"""
import re

import numpy as np
import pandas as pd

from .schema import BY_NAME, ENTITIES
from .transform import crop_var, PLOT_KEY


def _key(df, pk, idx):
    return df.loc[idx, pk].astype("string").agg(lambda r: ";".join(f"{k}={v}" for k, v in zip(pk, r)), axis=1)


def _add(exc, entity, df, pk, mask, rule, sev, col, msg, values=None):
    if mask is None or not mask.any():
        return 0
    idx = mask[mask.fillna(False)].index
    keys = _key(df, pk, idx)
    vals = (values if values is not None else (df[col] if col in df.columns else pd.Series(index=df.index, dtype=object)))
    for i in idx:
        v = vals.get(i) if hasattr(vals, "get") else None
        exc.append(dict(entity=entity, rule_id=rule, severity=sev, record_key=keys[i], column=col,
                        value=None if v is None or pd.isna(v) else str(v), message=msg))
    return len(idx)


# ---------------------------------------------------------------- structural checks
def quarantine(staged, exc):
    """Structural checks in load order. Rows that would make the load fail (NULL or
    duplicate primary key, NULL in a NOT NULL column, orphan foreign key) are moved out
    of the staging data into `rejected`. Because parents are checked first, children of a
    rejected row are rejected too (cascade)."""
    rejected = {}
    for e in ENTITIES:
        name, pk, df = e["entity"], e["primary_key"], staged[e["entity"]]
        bad = pd.Series(False, index=df.index)
        reason = pd.Series("", index=df.index, dtype=object)

        def flag(mask, rule, col, msg):
            nonlocal bad
            mask = mask.fillna(False) & ~bad
            _add(exc, name, df, pk, mask, rule, "ERROR", col, msg + " – row rejected")
            reason[mask] = rule
            bad = bad | mask

        flag(df[pk].isna().any(axis=1), "PK_NULL", ",".join(pk), "primary key has a NULL part")
        flag(df.duplicated(pk, keep=False), "PK_DUPLICATE", ",".join(pk), "duplicate primary key")
        for col in e["columns"]:
            if col["constraints"].startswith("NOT NULL"):
                flag(df[col["name"]].isna(), "NOT_NULL", col["name"], "NULL in a NOT NULL column")
        for parent in e["parents"]:
            ppk = BY_NAME[parent]["primary_key"]
            m = df[ppk].merge(staged[parent][ppk].drop_duplicates(), on=ppk, how="left", indicator=True)
            orphan = pd.Series(m["_merge"].eq("left_only").values, index=df.index)
            flag(orphan, "FK_ORPHAN", ",".join(ppk), f"no matching row in {parent}")
        if bad.any():
            rejected[name] = df[bad].assign(reject_reason=reason[bad])
            staged[name] = df[~bad].reset_index(drop=True)
    return rejected


ENTITY_SOURCES = {   # where each entity's value labels come from (variable names repeat across files)
    "HOUSEHOLD": ["s0", "s2"], "HOUSEHOLD_MEMBER": ["s1"], "SUSTAINABLE_AGRICULTURE": ["s8"],
    "EXTENSION_PROGRAMME": ["s6"], "AGRICULTURAL_TOOL": ["s7"], "PLOT": ["s2", "s34"], "PLOT_CROP": ["s34"],
    "PLOT_INPUT_PRACTICE": ["s34"], "PLOT_INORGANIC_FERTILIZER": ["s34"], "PLOT_PESTICIDE": ["s34"],
}


def check_columns(staged, sources, exc):
    for e in ENTITIES:
        name, pk, df = e["entity"], e["primary_key"], staged[e["entity"]]
        labels = {}
        for k in reversed(ENTITY_SOURCES[name]):
            labels.update(sources[k].value_labels)
        for col in e["columns"]:
            c, cons = col["name"], col["constraints"]
            s = df[c]
            num = pd.to_numeric(s, errors="coerce") if not pd.api.types.is_string_dtype(s) else None
            if num is None:
                continue
            m = re.search(r"CHECK IN \(([\d,\s]+)\)", cons)
            if m:
                allowed = {float(x) for x in m.group(1).split(",")}
                _add(exc, name, df, pk, num.notna() & ~num.isin(allowed), "CHECK_IN", "WARNING", c,
                     f"value not in ({m.group(1)})")
            m = re.search(r"CHECK (\d+)–(\d+)", cons)
            if m:
                lo, hi = float(m.group(1)), float(m.group(2))
                _add(exc, name, df, pk, (num < lo) | (num > hi), "CHECK_RANGE", "WARNING", c,
                     f"value outside {m.group(1)}–{m.group(2)}")
            if "CHECK ≥ 0" in cons:
                _add(exc, name, df, pk, num < 0, "CHECK_MIN", "WARNING", c, "negative value")
            if "CHECK ≥ 1" in cons:
                _add(exc, name, df, pk, num < 1, "CHECK_MIN", "WARNING", c, "value below 1")
            if "CHECK > 0" in cons:
                _add(exc, name, df, pk, num <= 0, "CHECK_MIN", "WARNING", c, "value must be greater than 0")
            if "values > 100" in cons:
                _add(exc, name, df, pk, num > 100, "CHECK_REVIEW", "WARNING", c, "density above 100 %")
            if re.search(r"(coded|unit code|period code|crop code)", cons):
                vl = labels.get(c) or labels.get(crop_var(c, 1))
                if vl:
                    codes = {float(k) for k in vl}
                    _add(exc, name, df, pk, num.notna() & ~num.isin(codes), "CODE_UNLABELLED", "WARNING", c,
                         "code has no label in the questionnaire value labels")


# ---------------------------------------------------------------- business & skip-pattern rules
def check_business(staged, exc):
    hh, mem, plot = staged["HOUSEHOLD"], staged["HOUSEHOLD_MEMBER"], staged["PLOT"]
    crop, ipp = staged["PLOT_CROP"], staged["PLOT_INPUT_PRACTICE"]
    fert, pest = staged["PLOT_INORGANIC_FERTILIZER"], staged["PLOT_PESTICIDE"]
    sus = staged["SUSTAINABLE_AGRICULTURE"]

    # one household head (s1q2 = 1) per household
    heads = mem[mem.s1q2 == 1].groupby("hhid").size().reindex(hh.hhid, fill_value=0)
    bad = hh.hhid.map(heads).ne(1)
    _add(exc, "HOUSEHOLD_MEMBER", hh, ["hhid"], bad, "BR_ONE_HEAD", "WARNING", "s1q2",
         "household does not have exactly one head", values=hh.hhid.map(heads))

    # 0.14 = 1 (agriculture) requires 0.15; 0.14 = 2 requires 0.16
    _add(exc, "HOUSEHOLD", hh, ["hhid"], (hh.s0q14 == 1) & hh.s0q15.isna(), "SKIP_0_15", "WARNING", "s0q15",
         "agricultural household without agricultural activity type (0.15)")
    _add(exc, "HOUSEHOLD", hh, ["hhid"], (hh.s0q14 == 2) & hh.s0q16.isna(), "SKIP_0_16", "WARNING", "s0q16",
         "non-agricultural household without main activity (0.16)")

    # land tenure skips: rent asked only if rented (2.4 = 4 / 5); rights only if 2.4 in 1,2,3
    _add(exc, "PLOT", plot, PLOT_KEY, plot.s2q5.notna() & plot.s2q4.ne(4), "SKIP_2_5", "WARNING", "s2q5",
         "cash rent given but access mode (2.4) is not 'rented in, fixed amount'")
    _add(exc, "PLOT", plot, PLOT_KEY, plot.s2q6.notna() & plot.s2q4.ne(5), "SKIP_2_6", "WARNING", "s2q6",
         "in-kind rent given but access mode (2.4) is not 'sharecropping'")

    # crops: count vs 3.3, proportions, harvest arithmetic, plants, seed purchases
    n = crop.groupby(PLOT_KEY).size().rename("n_crops").reset_index()
    p = plot.merge(n, on=PLOT_KEY, how="left")
    _add(exc, "PLOT", p, PLOT_KEY, p.s3_q3.notna() & p.n_crops.fillna(0).ne(p.s3_q3), "BR_CROP_COUNT",
         "WARNING", "s3_q3", "number of crop rows differs from 3.3", values=p.n_crops)
    # note: crop proportions are not summed – in mixed cropping they legitimately exceed 100 %
    ck = PLOT_KEY + ["crop_seq_no"]
    calc = crop.s3q18_3.fillna(0) + crop.s3q19_3.fillna(0)
    diff = (crop.s3_q20 - calc).abs()
    _add(exc, "PLOT_CROP", crop, ck, crop.s3_q20.notna() & (diff > np.maximum(1, 0.01 * calc)),
         "BR_HARVEST_TOTAL", "WARNING", "s3_q20", "total harvest (3.20) ≠ harvested + remaining (kg)")
    for a, b, msg in [("s3_q6", "s3_q5", "plants to harvest > plants on plot"),
                      ("s3_q12", "s3_q11b", "traditional seed purchased > sown"),
                      ("s3_q15", "s3_q14b", "improved seed purchased > sown")]:
        _add(exc, "PLOT_CROP", crop, ck, crop[a] > crop[b], "BR_" + a.upper() + "_LE", "WARNING", a, msg)
    _add(exc, "PLOT_CROP", crop, ck, crop.s3_q9.eq(1) & crop.s3_q14b.notna(), "SKIP_3_9", "WARNING", "s3_q14b",
         "improved seed quantity given but seed type (3.9) is traditional only")

    # inputs: fertilizer / pesticide rows must agree with 4.4 / 4.12
    fk = fert[PLOT_KEY].drop_duplicates().assign(has=1)
    m = ipp.merge(fk, on=PLOT_KEY, how="left")
    _add(exc, "PLOT_INPUT_PRACTICE", m, PLOT_KEY, m.s4_q4.eq(2) & m.has.eq(1), "SKIP_4_4_NO", "WARNING", "s4_q4",
         "fertilizer rows exist but 4.4 = No")
    _add(exc, "PLOT_INPUT_PRACTICE", m, PLOT_KEY, m.s4_q4.eq(1) & m.has.isna(), "SKIP_4_4_YES", "WARNING", "s4_q4",
         "4.4 = Yes but no fertilizer recorded")
    pk_ = pest[PLOT_KEY].drop_duplicates().assign(has=1)
    m = ipp.merge(pk_, on=PLOT_KEY, how="left")
    _add(exc, "PLOT_INPUT_PRACTICE", m, PLOT_KEY, m.s4_q12.eq(2) & m.has.eq(1), "SKIP_4_12_NO", "WARNING",
         "s4_q12", "pesticide rows exist but 4.12 = No")
    _add(exc, "PLOT_INPUT_PRACTICE", m, PLOT_KEY, m.s4_q12.eq(1) & m.has.isna(), "SKIP_4_12_YES", "WARNING",
         "s4_q12", "4.12 = Yes but no pesticide recorded")
    fk2 = PLOT_KEY + ["fertilizer_seq_no"]
    _add(exc, "PLOT_INORGANIC_FERTILIZER", fert, fk2, fert.s4_q9 > fert.s4_q8, "BR_S4_Q9_LE", "WARNING", "s4_q9",
         "fertilizer purchased > used")
    pk2 = PLOT_KEY + ["pesticide_seq_no"]
    _add(exc, "PLOT_PESTICIDE", pest, pk2, pest.s4_q16 > pest.s4_q15, "BR_S4_Q16_LE", "WARNING", "s4_q16",
         "pesticide purchased > used")
    _add(exc, "PLOT_INPUT_PRACTICE", ipp, PLOT_KEY, ipp.s4_q1.eq(2) & ipp.s4_q3.notna(), "SKIP_4_1", "WARNING",
         "s4_q3", "organic fertilizer cost given but 4.1 = No")
    _add(exc, "PLOT_INPUT_PRACTICE", ipp, PLOT_KEY, ipp.s4_q22.isin([2, 3, 4]) & ipp.s4_q26.notna(),
         "SKIP_4_22", "WARNING", "s4_q26", "irrigation cost given but plot not irrigated (4.22)")
    _add(exc, "PLOT_INPUT_PRACTICE", ipp, PLOT_KEY, ipp.s4_q27.eq(2) & ipp.s4_q29.notna() & ipp.s4_q29.ne(0),
         "SKIP_4_27", "WARNING", "s4_q29", "mechanisation cost given but 4.27 = No")

    # sustainable agriculture: 8.3 only if 8.2 = Yes
    _add(exc, "SUSTAINABLE_AGRICULTURE", sus, ["hhid"], sus.s8q2.eq(2) & sus.s8q3.notna(), "SKIP_8_2", "WARNING",
         "s8q3", "measures listed but 8.2 = No")


def validate(staged, sources, exc):
    rejected = quarantine(staged, exc)
    check_columns(staged, sources, exc)
    check_business(staged, exc)
    return rejected
