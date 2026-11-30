# SOURCE.md - Ticket prices vs. stock price (El Al and Israir)

## 1. Data sources

| | Ticket prices | Stock prices |
|---|---|---|
| Name | Ignav Flight Fares API | Yahoo Finance chart endpoint |
| Address used by collect.sh | https://ignav.com/api/fares/one-way | https://query1.finance.yahoo.com/v8/finance/chart/ELAL.TA <br> https://query1.finance.yahoo.com/v8/finance/chart/ISRG.TA |
| Web page | https://ignav.com | https://finance.yahoo.com/quote/ELAL.TA <br> https://finance.yahoo.com/quote/ISRG.TA |
| Access method | REST API, `curl -X POST` with a JSON body and the API key in the `X-Api-Key` header | `curl` GET request (with a browser `User-Agent` header) |
| Format returned | JSON | JSON |
| Format saved | CSV (converted with `jq`) | CSV (converted with `jq`) |
| Key / username required? | Yes, a personal API key, read from the `IGNAV_API_KEY` environment variable | No |
| License / terms of use | Commercial API, 1,000 free requests and then $2 per 1,000 | Free, for personal and educational use |
| Sampling frequency | Once a day, Monday to Thursday, after the Tel Aviv Stock Exchange closes | In the same run as the ticket prices |

## 2. What is collected

### Ticket prices (from Ignav)

We collect one way ticket prices from Tel Aviv on the three busiest routes of each airline:

| Airline | Routes |
|---|---|
| El Al | New York (`JFK`), Paris (`CDG`), London (`LHR`) |
| Israir | Batumi (`BUS`), Budapest (`BUD`), Athens (`ATH`) |

For each route we check flights 7, 30 and 90 days ahead and keep the cheapest flight of that day (if there is no flight on that date, we take the nearest flight one day before or after it). This gives us 18 prices per day (2 airlines x 3 routes x 3 dates).

### Stock prices (from Yahoo Finance)

We collect the closing price of each airline's stock on the Tel Aviv Stock Exchange (El Al: `ELAL.TA`, Israir: `ISRG.TA`).

## 3. How collect.sh works

1. Creates the folder `raw/YYYY-MM-DD/` (the date of the run) and the output file `raw/YYYY-MM-DD/HHMM.csv` (the time of the run).
2. Downloads the stock price of each airline with `curl` and extracts it with `jq`.
3. For every airline, route and date ahead, sends a request to Ignav with `curl`, and uses `jq` to keep only the flights of the right airline and take the minimum `price.amount`.
4. Writes one CSV row per route and date ahead.
5. The JSON responses are only kept in a temporary file during the run and are deleted at the end. Only the CSV is saved.

The script must be run from the root of the repository (it writes to `raw/` relative to the current folder), with `IGNAV_API_KEY` set.

## 4. Schema

### Raw files (`raw/YYYY-MM-DD/HHMM.csv`)

This is what `collect.sh` writes. Each row is one ticket price: one airline, one destination and one date ahead, in one run.

| Column | Content | Units / format |
|---|---|---|
| `airline` | The airline | `ELAL` / `ISRAIR` |
| `destination` | Destination airport (all flights leave from Tel Aviv) | IATA code: `JFK`, `CDG`, `LHR`, `BUS`, `BUD`, `ATH` |
| `days_ahead` | Number of days between the run and the flight. Usually 7, 30 or 90, and one day less or more when we took the nearest flight | Days |
| `price_usd` | Price of the cheapest direct flight of that airline on that day | US dollars |
| `stock_price_ils` | Last traded price of the airline's stock (closing price) | Shekels |

Example (`raw/2026-11-19/2010.csv`):

```
airline,destination,days_ahead,price_usd,stock_price_ils
ELAL,JFK,7,722,21.46
ELAL,JFK,29,682,21.46
ISRAIR,ATH,90,89,1.663
```

### Combined file (`dataset.csv`)

`dataset.csv` is not created by `collect.sh`. It will be built in a later step by joining all the raw files into one file and adding a `collected_at` column, taken from the folder name and the file name of each raw file:

| Column | Content | Units / format |
|---|---|---|
| `collected_at` | Date and time of the run | `YYYY-MM-DD HH:MM`, Israel time |

All the other columns are the same as in the raw files.

## 5. Why these fields

Both sources return much more information than we need, so `jq` keeps only the fields that are relevant for our research question and everything else is dropped.

We also don't save the daily average price. We calculate it later in the analysis from the individual prices.

### Ignav fields we use

| Ignav field | What we do with it |
|---|---|
| `price.amount` | The minimum over the matching flights is saved as `price_usd` |
| `outbound.segments[0].marketing_carrier_code` | Used to keep only flights of the airline we asked for (`LY` / `6H`). Saved as `airline` (`ELAL` / `ISRAIR`) |

### Ignav fields we drop

| Ignav field | Why we drop it |
|---|---|
| `origin` | Always TLV |
| `destination` | We already know it from the request |
| `price.currency` | Always USD, and the unit is already in the column name |
| `cabin_class` | Always economy |
| `departure_date`, `departure_time_local` | `days_ahead` already holds the day we asked for |
| `flight_number` | We look at prices, not at specific flights |
| `departure_airport`, `arrival_airport` | Same for every route |
| `arrival_time_local`, `departure_time_utc`, `arrival_time_utc` | Flight times, not related to the price |
| `departure_timezone`, `arrival_timezone` | Same for every airport |
| `duration_minutes` (flight and segment) | Same for every route |
| `aircraft` | Not related to our research question |
| `carrier`, `operating_carrier_name` | Already covered by `airline` |
| `has_mixed_carriers` | Always false, because we only ask for one airline and direct flights |
| `bags` | Baggage allowance, not related to price changes |
| `price.status` | Technical status of the price |
| `observed_at` | When Ignav got the data, the run time is already in the file name |
| `ignav_id` | Internal ID for booking links |

### Yahoo Finance fields

We only use `chart.result[0].meta.regularMarketPrice`. Everything else in the response is dropped: the rest of the `meta` block (currency, exchange, previous close, day high and low, volume, 52-week range and so on) and the `timestamp` and `indicators` arrays.

## 6. Field translation (source to schema)

| Field in the source | Column in the schema |
|---|---|
| Ignav `price.amount` (minimum) | `price_usd` |
| Ignav `marketing_carrier_code` (`LY` / `6H`) | `airline` (`ELAL` / `ISRAIR`) |
| Destination sent in the request | `destination` |
| The offset the script asked for (7/30/90, or ±1 day) | `days_ahead` |
| Yahoo `meta.regularMarketPrice` / 100 | `stock_price_ils` |
| Folder name and file name of the raw file | `collected_at` (only in `dataset.csv`) |

## 7. Expected size after one semester

We plan to collect once a day, Monday to Thursday. A semester is about 13 weeks, so we expect around 52 samples.

`raw/` folder: each sample is one small CSV file with up to 18 rows. One file is about 0.5 KB, so after 52 samples the whole folder will be about 30 KB.

`dataset.csv`: 52 samples x 18 rows is about 940 rows. Each row is about 43 characters, so the file will be about 40 KB.

Both are very small, so storage is not a problem for this project.

API requests: each sample needs 18 requests to Ignav, plus a few more on days when we need to look for a flight one day before or after. Over the semester this is around 1,000 requests, which is about the size of Ignav's free tier, so in the worst case it will cost a dollar or two.
