#!/bin/bash
set -euo pipefail

# api key
if [ ! -f "$HOME/.ignav_key" ]; then
    echo "Error: $HOME/.ignav_key not found" >&2
    exit 1
fi
IGNAV_API_KEY=$(tr -d '[:space:]' < "$HOME/.ignav_key")

UA="FlightStockPrice/1.0 (Ron Amit, Tal Hacham; ron.amit01@post.runi.ac.il, tal.hacham@post.runi.ac.il; +https://github.com/Ronamit01/RonTal_project) curl"

# UTC time only
DAY=$(date -u +%Y-%m-%d)
TIME=$(date -u +%H%M)
OUT_DIR="raw/$DAY"
OUT="$OUT_DIR/$TIME.csv"

# Temporary files for atomic write
TMP_JSON=$(mktemp)
TMP_CSV=$(mktemp)
trap 'rm -f "$TMP_JSON" "$TMP_CSV"' EXIT

get_stock() {
    code=$(curl -sS --retry 3 --retry-delay 5 --max-time 20 \
        --user-agent "$UA" -o "$TMP_JSON" -w '%{http_code}' \
        "https://query1.finance.yahoo.com/v8/finance/chart/$1") || return 1
    [ "$code" = "200" ] || return 1
    jq -e '.chart.result[0].meta.regularMarketPrice | numbers / 100' "$TMP_JSON"
}

# stock can be empty if yahoo fails
ELAL_STOCK=$(get_stock ELAL.TA || true)
ISRAIR_STOCK=$(get_stock ISRG.TA || true)

get_fare() {
    local target_date code
    target_date=$(date -u -d "+$3 days" +%Y-%m-%d)
    code=$(curl -sS --retry 3 --retry-delay 5 --max-time 20 \
        --user-agent "$UA" -o "$TMP_JSON" -w '%{http_code}' \
        -X POST "https://ignav.com/api/fares/one-way" \
        -H "X-Api-Key: $IGNAV_API_KEY" \
        -H "Content-Type: application/json" \
        -d "{\"origin\":\"TLV\",\"destination\":\"$2\",\"departure_date\":\"$target_date\",\"airlines_include\":[\"$1\"],\"max_stops\":0}") || return 1
    [ "$code" = "200" ] || return 1
    jq -r --arg c "$1" --arg d "$3" '
        .itineraries | arrays
        | [.[]
           | select(.outbound.segments[0].marketing_carrier_code == $c)
           | .price.amount]
        | min // empty
        | "\($d),\(.)"' "$TMP_JSON"
}

echo "airline,destination,days_ahead,price_usd,stock_price_ils" > "$TMP_CSV"

add_row() {
    for d in $4 $(($4 - 1)) $(($4 + 1)); do
        result=$(get_fare "$1" "$3" "$d" || true)
        if [ -n "$result" ]; then
            echo "$2,$3,$result,$5" >> "$TMP_CSV"
            return
        fi
    done
}

for dest in JFK CDG LHR; do
    for n in 7 30 90; do
        add_row LY ELAL "$dest" "$n" "$ELAL_STOCK"
    done
done

for dest in BUS BUD ATH; do
    for n in 7 30 90; do
        add_row 6H ISRAIR "$dest" "$n" "$ISRAIR_STOCK"
    done
done

# check we got at least one row
if [ "$(wc -l < "$TMP_CSV")" -le 1 ]; then
    echo "Error: Collected CSV has no data rows, aborting." >&2
    exit 1
fi

# move to raw
mkdir -p "$OUT_DIR"
mv "$TMP_CSV" "$OUT"
echo "Saved $OUT"
