#!/usr/bin/env bash
failures=0

fail() { echo "[FAIL] $1" >&2; failures=$((failures + 1)); }
pass() { echo "[PASS] $1"; }

check_structure() {
  echo "== Phase 1: Structure =="
  local d
  for d in batches scripts tests/sample_batches; do
    if [[ -d "$d" ]]; then pass "directory $d exists"; else fail "missing directory $d"; fi
  done
  if [[ -f tests/expected_output.txt ]]; then pass "tests/expected_output.txt exists"; else fail "missing tests/expected_output.txt"; fi
}

check_scripts() {
  echo "== Phase 2: Script Hygiene & Syntax =="
  local script first
  for script in scripts/*.sh; do
    first="$(head -n 1 "$script")"
    if [[ "$first" == "#!/usr/bin/env bash" || "$first" == "#!/bin/bash" ]]; then
      pass "$script shebang"
    else
      fail "$script has bad shebang"
    fi
    if [[ -x "$script" ]]; then pass "$script executable"; else fail "$script is not executable"; fi
    if bash -n "$script"; then pass "$script syntax OK"; else fail "$script has syntax errors"; fi
  done
}

check_secrets() {
  echo "== Phase 3: Secret Scan =="
  local hits
  hits="$(grep -rnE --exclude="check_ledger.sh" "CARD_NUMBER=|CVV=|SECRET_KEY=" batches/ scripts/)"
  if [[ -n "$hits" ]]; then
    echo "$hits" >&2
    fail "possible secret found"
  else
    pass "no secrets found"
  fi
}

check_batches() {
  echo "== Phase 4: CSV Schema Validation =="
  local file line_no tx_id category status amount extra
  for file in batches/*.csv; do
    if [[ -s "$file" ]]; then pass "$file is non-empty"; else fail "$file is empty"; continue; fi
    line_no=0
    while IFS=, read -r tx_id category status amount extra || [[ -n "$tx_id" ]]; do
      line_no=$((line_no + 1))
      amount="${amount%$'\r'}"
      if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
        fail "$file:$line_no wrong column count or empty field"
      fi
      if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
        fail "$file:$line_no invalid status '$status'"
      fi
      if [[ ! "$amount" =~ ^[0-9]+$ ]] || (( amount <= 0 )); then
  fail "$file:$line_no invalid amount '$amount'"
fi
    done < "$file"
  done
}

check_functional_test() {
  echo "== Phase 5: Functional Test =="
  if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
    pass "report matches expected output"
  else
    fail "report differs from tests/expected_output.txt"
  fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if (( failures == 0 )); then
  echo "RESULT: ALL CHECKS PASSED!"
  exit 0
else
  echo "RESULT: $failures CHECK(S) FAILED!" >&2
  exit 1
fi
