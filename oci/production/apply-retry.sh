#!/usr/bin/env bash
# Re-run `terraform apply -auto-approve` while OCI answers "Out of host
# capacity" (free A1 capacity in a region is often exhausted). Any other
# error stops immediately. Review `terraform plan` first: this applies
# without asking.
#
# Usage: ./apply-retry.sh [max_runtime_seconds]   (default 21600 = 6 h)
# Env:   MIN_DELAY (60), MAX_DELAY (120), STEP (15) seconds between tries
set -uo pipefail

cd "$(dirname "$0")"

MAX_RUNTIME="${1:-21600}"
MIN_DELAY="${MIN_DELAY:-60}"
MAX_DELAY="${MAX_DELAY:-120}"
STEP="${STEP:-15}"

log="apply-retry.$(date +%Y%m%d-%H%M%S).log"
start=$(date +%s)
delay=$MIN_DELAY
attempt=0

while :; do
  attempt=$((attempt + 1))
  echo "[$(date '+%F %T')] attempt $attempt" | tee -a "$log"

  out=$(terraform apply -auto-approve -input=false -no-color 2>&1)
  rc=$?
  printf '%s\n' "$out" >> "$log"

  if [ $rc -eq 0 ]; then
    echo "[$(date '+%F %T')] apply succeeded on attempt $attempt" | tee -a "$log"
    terraform output
    exit 0
  fi

  if ! grep -qiE 'out of host capacity|TooManyRequests|429' <<<"$out"; then
    echo "[$(date '+%F %T')] apply failed with a non-capacity error; see $log" | tee -a "$log"
    printf '%s\n' "$out" | tail -20
    exit $rc
  fi

  elapsed=$(( $(date +%s) - start ))
  if [ $((elapsed + delay)) -ge "$MAX_RUNTIME" ]; then
    echo "[$(date '+%F %T')] still out of capacity after ${elapsed}s; giving up (max ${MAX_RUNTIME}s)" | tee -a "$log"
    exit 75
  fi

  jitter=$((RANDOM % 10))
  echo "[$(date '+%F %T')] out of capacity; retrying in $((delay + jitter))s" | tee -a "$log"
  sleep $((delay + jitter))
  delay=$((delay + STEP))
  [ "$delay" -gt "$MAX_DELAY" ] && delay=$MAX_DELAY
done
