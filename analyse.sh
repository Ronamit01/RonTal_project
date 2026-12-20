#!/bin/bash

INPUT="data/dataset.csv"
OUTPUT="data/findings.csv"

if [ ! -f "$INPUT" ]; then
    echo "Error: $INPUT not found"
    exit 1
fi

python3 - "$INPUT" "$OUTPUT" << 'EOF'
import csv, sys
from collections import defaultdict

# Group prices by airline, destination, and date
data = defaultdict(lambda: {"prices": [], "stocks": []})

with open(sys.argv[1], encoding="utf-8") as f:
    for r in csv.DictReader(f):
        date = r["collected_at"].split(" ")[0]
        key = (r["airline"].strip(), r["destination"].strip(), date)
        data[key]["prices"].append(float(r["price_usd"]))
        data[key]["stocks"].append(float(r["stock_price_ils"]))

# Organize by route (airline + destination) to calculate day-over-day change
routes = defaultdict(list)
for (airline, dest, date), vals in data.items():
    avg_price = sum(vals["prices"]) / len(vals["prices"])
    avg_stock = sum(vals["stocks"]) / len(vals["stocks"])
    routes[(airline, dest)].append((date, avg_price, avg_stock))

rows = []
for (airline, dest), series in sorted(routes.items()):
    series.sort()
    for i, (date, price, stock) in enumerate(series):
        if i == 0:
            p_chg, s_chg = "", ""
        else:
            prev_price, prev_stock = series[i - 1][1], series[i - 1][2]
            p_chg = f"{(price - prev_price) / prev_price * 100:.2f}"
            s_chg = f"{(stock - prev_stock) / prev_stock * 100:.2f}"
        rows.append([date, airline, dest, f"{stock:.2f}", f"{price:.2f}", p_chg, s_chg])

rows.sort()

with open(sys.argv[2], "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f)
    w.writerow(["date", "airline", "destination", "stock_price_ils", "avg_price_usd", "price_change_pct", "stock_change_pct"])
    w.writerows(rows)

print(f"Done! Saved {len(rows)} rows to {sys.argv[2]}")
EOF
