#!/bin/bash
# Kliniki360 - prepares the Python environment and the population file on a Mac.
set -e
cd "$(dirname "$0")"

if [ ! -d website/.venv ]; then
  python3 -m venv website/.venv
fi
source website/.venv/bin/activate
pip install --quiet --upgrade pip
pip install --quiet -r website/requirements.txt
echo "Python environment ready: website/.venv"

if [ ! -f population.csv ]; then
  python3 get_population.py
else
  echo "population.csv already exists"
fi
