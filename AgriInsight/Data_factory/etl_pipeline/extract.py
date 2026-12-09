"""EXTRACT: read the raw AHS 2024 Stata files.

Each file is read with its value labels kept as metadata (not applied), so codes stay as
codes in staging and the labels go to the codebook. Some files are UTF-8 and some are
Windows-1252; the reader tries UTF-8 first and falls back to cp1252.
"""
import hashlib
import logging
import re
from dataclasses import dataclass, field
from pathlib import Path

import pandas as pd
import pyreadstat

log = logging.getLogger(__name__)

# Logical name -> distinctive part of the file name (files may carry upload prefixes)
SOURCES = {
    "s0": "AHS2024_Section0",
    "s1": "Section1_HOUSEHOLD_MEMBERS",
    "s2": "Section2_LAND_TENURE",
    "s34": "Section3_4_CROP_GROWN",
    "s6": "Section6_EXTENSION_SERVICES",
    "s7": "Section7_AGRICULTURAL_TOOLS",
    "s8": "Section8_SUSTAINABLE_AGRICULTURE",
}
ENCODINGS = (None, "cp1252")   # None = file's declared/UTF-8 encoding


@dataclass
class Source:
    key: str
    path: Path
    df: pd.DataFrame
    encoding: str
    sha256: str
    variable_labels: dict = field(default_factory=dict)   # var -> question text
    value_labels: dict = field(default_factory=dict)      # var -> {code: label}


def _sha256(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def find_file(raw_dir: Path, pattern: str) -> Path:
    normalized_pattern = re.sub(r"[^a-z0-9]", "", pattern.lower())
    hits = sorted(
        p for p in raw_dir.glob("*.dta")
        if normalized_pattern in re.sub(r"[^a-z0-9]", "", p.stem.lower())
    )
    if not hits:
        raise FileNotFoundError(f"No .dta file matching '{pattern}' in {raw_dir}")
    if len(hits) > 1:
        log.warning("Several files match '%s'; using %s", pattern, hits[0].name)
    return hits[0]


def read_dta(path: Path):
    last_err = None
    for enc in ENCODINGS:
        try:
            df, meta = pyreadstat.read_dta(str(path), encoding=enc, apply_value_formats=False)
            return df, meta, (enc or "utf-8")
        except UnicodeDecodeError as e:
            last_err = e
    raise last_err


def extract(raw_dir: Path) -> dict:
    sources = {}
    for key, pattern in SOURCES.items():
        path = find_file(raw_dir, pattern)
        df, meta, enc = read_dta(path)
        vvl = {var: meta.value_labels[ls] for var, ls in meta.variable_to_label.items() if ls in meta.value_labels}
        sources[key] = Source(key, path, df, enc, _sha256(path),
                              dict(zip(meta.column_names, meta.column_labels)), vvl)
        log.info("Extracted %-4s %-90s %6d rows x %3d cols  (%s)", key, path.name, *df.shape, enc)
    return sources
