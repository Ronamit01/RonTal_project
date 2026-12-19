#!/bin/bash
set -euo pipefail

mkdir -p data
rm -f data/dataset.csv

echo "collected_at,airline,destination,days_ahead,price_usd,stock_price_ils" > data/dataset.csv

TMP_ROWS=$(mktemp)
trap 'rm -f "$TMP_ROWS"' EXIT

for file in raw/*/*.csv; do
    [ -e "$file" ] || continue
    day=$(basename "$(dirname "$file")")
    hhmm=$(basename "$file" .csv)
    collected_at="${day} ${hhmm:0:2}:${hhmm:2:2}"

    tail -n +2 "$file" | while IFS= read -r line; do
        [ -n "$line" ] && echo "${collected_at},${line}"
    done >> "$TMP_ROWS"
done

sort -u "$TMP_ROWS" >> data/dataset.csv
echo "Created data/dataset.csv with $(( $(wc -l < data/dataset.csv) - 1 )) rows."
