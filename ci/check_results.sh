#!/usr/bin/env bash
# Reads the rebuild log and fails the build if anything went wrong.
LOG="$1"
fail=0

if grep -E '^FAIL' "$LOG"; then
  echo "::error::A business-rule or trigger test FAILED (lines above)"; fail=1
fi
if grep -E 'Failed: *[1-9]' "$LOG"; then
  echo "::error::The rule test summary reports failures"; fail=1
fi
if grep -iE 'created with compilation errors' "$LOG"; then
  echo "::error::A package, trigger or view compiled with errors"; fail=1
fi
if grep -E '^SP2-' "$LOG"; then
  echo "::error::SQL*Plus could not run part of a script"; fail=1
fi
if ! grep -q '^INVALID_OBJECTS=0' "$LOG"; then
  echo "::error::There are invalid database objects"; grep '^INVALID_OBJECTS=' "$LOG"; fail=1
fi
if ! grep -q '^TRADE_RECORDS=212787' "$LOG"; then
  echo "::error::The data load did not produce the expected 212,787 trade records"; grep '^TRADE_RECORDS=' "$LOG"; fail=1
fi
if ! grep -q '===== DONE =====' "$LOG"; then
  echo "::error::The rebuild did not run to the end"; fail=1
fi

echo "----- Summary -----"
echo "PASS lines:   $(grep -c '^PASS' "$LOG")"
grep -E '^(Passed:|INVALID_OBJECTS=|TRADE_RECORDS=|WORLD_TOTALS=|PREDICTIONS=|APP_VIEWS=)' "$LOG"

if [ "$fail" -eq 0 ]; then echo "All checks passed."; fi
exit $fail
