

#!/usr/bin/env bash
# QuickTill health gate.
#
# Usage:
#   scripts/health-check.sh <API_URL> [FRONTEND_URL] [full|rollback]
#
# full     = Complete staging/production release validation.
# rollback = Compatibility checks for restored older releases.

set -euo pipefail

API="${1:?Usage: $0 <API_URL> [FRONTEND_URL] [full|rollback]}"
WEB="${2:-}"
MODE="${3:-full}"

API="${API%/}"
WEB="${WEB%/}"
fail=0

case "$MODE" in
  full|rollback) ;;
  *)
    echo "Invalid mode: $MODE (use full or rollback)"
    exit 1
    ;;
esac

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

check() {
  local name="$1"
  shift

  if "$@"; then
    echo "PASS  $name"
  else
    echo "FAIL  $name"
    fail=1
  fi
}

# Basic service checks

health_ok() {
  curl -fsS --max-time 5 "$API/health" |
    grep -q '"status":"healthy"'
}

version_ok() {
  curl -fsS --max-time 5 "$API/version" |
    grep -Eq '"version"[[:space:]]*:[[:space:]]*"[^"]+"'
}

frontend_ok() {
  [ -n "$WEB" ] &&
    curl -fsS --max-time 5 "$WEB/" |
    grep -qi '<div id="root">'
}

# Basic checkout smoke test, also used for rollback compatibility.

coffee_checkout_ok() {
  local response

  response=$(curl -fsS --max-time 5 \
    -X POST "$API/api/checkout" \
    -H 'Content-Type: application/json' \
    -d '{"items":[{"name":"Coffee","quantity":2}]}') || return 1

  jq -e '.total == 3000' <<< "$response" >/dev/null
}

empty_basket_rejected() {
  local code

  code=$(curl -s -o /dev/null -w '%{http_code}' \
    --max-time 5 \
    -X POST "$API/api/checkout" \
    -H 'Content-Type: application/json' \
    -d '{"items":[]}')

  [ "$code" = "400" ]
}

# Full release checks

backend_catalogue_ok() {
  curl -fsS --max-time 5 "$API/api/products" \
    -o "$TMP_DIR/backend-products.json" &&
    jq -e 'type == "object" and length > 0' \
      "$TMP_DIR/backend-products.json" >/dev/null
}

frontend_catalogue_ok() {
  [ -n "$WEB" ] &&
    curl -fsS --max-time 5 "$WEB/products.json" \
      -o "$TMP_DIR/frontend-products.json" &&
    jq -e 'type == "array" and length > 0' \
      "$TMP_DIR/frontend-products.json" >/dev/null
}

catalogues_match() {
  jq -e '
    . as $frontend |
    input as $backend |
    ($frontend | length) == ($backend | length) and
    ([ $frontend[].name ] | length) ==
    ([ $frontend[].name ] | unique | length) and
    all($frontend[];
      . as $item |
      $backend[$item.name] == $item.price
    )
  ' "$TMP_DIR/frontend-products.json" \
    "$TMP_DIR/backend-products.json" >/dev/null
}

all_products_checkout_ok() {
  local count=0
  local product name price expected response

  while IFS= read -r product; do
    name=$(jq -r '.name' <<< "$product")
    price=$(jq -r '.price' <<< "$product")
    expected=$((price * 2))

    response=$(curl -fsS --max-time 5 \
      -X POST "$API/api/checkout" \
      -H 'Content-Type: application/json' \
      -d "$(jq -cn --arg name "$name" \
        '{items:[{name:$name,quantity:2}]}')") || {
          echo "Checkout request failed for: $name"
          return 1
        }

    jq -e --argjson expected "$expected" \
      '.total == $expected' <<< "$response" >/dev/null || {
        echo "Incorrect checkout total for: $name"
        return 1
      }

    echo "  Verified: $name"
    count=$((count + 1))
  done < <(jq -c '.[]' "$TMP_DIR/frontend-products.json")

  [ "$count" -gt 0 ]
}

# Run checks

echo "QuickTill health gate: $MODE mode"

check "GET /health returns healthy" health_ok
check "GET /version returns a version" version_ok

if [ -n "$WEB" ]; then
  check "Frontend page is served" frontend_ok
fi

check "Empty basket is rejected" empty_basket_rejected

if [ "$MODE" = "rollback" ]; then
  check "Coffee checkout works" coffee_checkout_ok
else
  check "jq is available" command -v jq
  check "Backend catalogue is available" backend_catalogue_ok
  check "Frontend catalogue is available" frontend_catalogue_ok

  if [ "$fail" -eq 0 ]; then
    check "Frontend and backend catalogues match" catalogues_match
    check "Checkout works for every product" all_products_checkout_ok
  fi
fi

if [ "$fail" -ne 0 ]; then
  echo "Health gate FAILED"
  exit 1
fi

echo "Health gate PASSED"
