#!/bin/bash
set -euo pipefail

# Expected schedule per SOURCE.md: once a day, Monday (1) to Thursday (4)
if [ ! -d raw ]; then
    echo "Error: raw/ directory not found." >&2
    exit 1
fi

start_date=$(ls -1 raw | grep -E '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' | sort | head -n 1)
end_date=$(date -u +%Y-%m-%d)

if [ -z "$start_date" ]; then
    echo "No date folders found in raw/."
    exit 0
fi

echo "Checking gaps from $start_date to $end_date (Mon-Thu expected)..."
current="$start_date"
missing_count=0

while [[ "$current" < "$end_date" || "$current" == "$end_date" ]]; do
    dow=$(date -u -d "$current" +%u)
    if [ "$dow" -ge 1 ] && [ "$dow" -le 4 ]; then
        if [ ! -d "raw/$current" ] || [ -z "$(ls -A "raw/$current"/*.csv 2>/dev/null || true)" ]; then
            echo "Missing: $current"
            missing_count=$((missing_count + 1))
        fi
    fi
    current=$(date -u -d "$current + 1 day" +%Y-%m-%d)
done

if [ "$missing_count" -eq 0 ]; then
    echo "No gaps found!"
else
    echo "Total missing days: $missing_count"
fi
