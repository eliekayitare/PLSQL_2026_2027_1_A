#!/usr/bin/env python3
"""AHS 2024 staging ETL.

Reads the raw Stata (.dta) section files, reshapes them into the 10-entity database
design and writes load-ready CSV files plus reference and data-quality files.

Usage:
    python run_etl.py --raw <folder with .dta files> --out <staging folder>
"""
import argparse
import logging
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

from etl_pipeline.extract import extract
from etl_pipeline.transform import transform
from etl_pipeline.validate import validate
from etl_pipeline.pre_load_prep import write_staging


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--raw", default="raw", type=Path, help="folder containing the AHS2024_*.dta files")
    ap.add_argument("--out", default="staging", type=Path, help="output staging folder")
    ap.add_argument("--strict", action="store_true", help="exit with code 2 if any ERROR is found")
    args = ap.parse_args(argv)

    args.out.mkdir(parents=True, exist_ok=True)
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)-7s %(message)s",
                        handlers=[logging.StreamHandler(sys.stdout),
                                  logging.FileHandler(args.out / "etl_log.txt", mode="w", encoding="utf-8")])
    log = logging.getLogger("ahs_etl")
    started = datetime.now(timezone.utc).isoformat(timespec="seconds")
    t0 = time.time()

    log.info("EXTRACT from %s", args.raw.resolve())
    sources = extract(args.raw)
    exceptions = []
    log.info("TRANSFORM")
    staged, lineage = transform(sources, exceptions)
    log.info("VALIDATE")
    rejected = validate(staged, sources, exceptions)
    log.info("WRITE staging to %s", args.out.resolve())
    manifest, _ = write_staging(args.out, staged, lineage, sources, exceptions, started, rejected)

    e = manifest["exceptions"]
    log.info("Done in %.1fs – %d errors (rows rejected), %d warnings (rows kept, flagged)",
             time.time() - t0, e["errors"], e["warnings"])
    return 2 if args.strict and e["errors"] else 0


if __name__ == "__main__":
    sys.exit(main())
