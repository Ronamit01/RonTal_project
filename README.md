Ron Amit Tal Hacham
https://github.com/Ronamit01/RonTal_project.git

## Project Overview
Automated data collection pipeline comparing daily one-way flight ticket prices (via the Ignav Flight Fares API) against daily stock closing prices on the Tel Aviv Stock Exchange (via Yahoo Finance) for El Al (`ELAL.TA`) and Israir (`ISRG.TA`).

### Repository Structure
* `bin/collect.sh` — Main data collection script executed via `cron`.
* `raw/YYYY-mm-dd/HHMM.csv` — Daily raw CSV snapshots timestamped in UTC.
* `SOURCE.md` — Full documentation of data sources, schema, and sampling design.

### Cron Schedule
Configured on the course server (`eran-linux`) to run Monday through Thursday at 18:00 IST (`0 18 * * 1-4`), after the Tel Aviv Stock Exchange closes:
```cron
0 18 * * 1-4 cd /home/tal.hacham/RonTal_project && ./bin/collect.sh >> /home/tal.hacham/cron.log 2>&1
Incident & Troubleshooting Log
Incident 1: Non-Interactive Cron Environment, API Key Scope, and Partial/Empty File Risk
When it happened: November 30, 2026 (when adapting bin/collect.sh for unattended server execution via cron).

What we observed and how we diagnosed it: Reviewing the initial script before scheduling cron showed that it relied on $IGNAV_API_KEY from an interactive shell session, used local date instead of UTC, lacked curl timeouts, and appended rows directly to the target file in raw/ without validating that data rows were actually collected.

Root cause: cron runs in a minimal non-interactive environment without user shell variables, and direct line-by-line writes without timeouts or row-count validation risk leaving half-written or header-only CSV files in raw/ if an API request hangs or returns empty results.

Fix applied: Stored the API key outside the repository in ~/.ignav_key (chmod 600) and loaded it inside bin/collect.sh, switched all timestamps to UTC (date -u), added set -euo pipefail and curl -fsS --max-time 20, implemented atomic writes (mktemp + mv) with trap cleanup, and added a row-count guard ([ "$(wc -l < "$TMP_CSV")" -le 1 ]) to abort before mv if no data rows were collected.

Why this fix: Keeping credentials outside Git prevents accidental exposure, date -u guarantees consistent UTC folder and file naming, and combining atomic mv with row-count validation ensures raw/ only ever receives complete, non-empty CSV snapshots.

Incident 2: Cron Timezone Mismatch (IST vs. UTC)
When it happened: November 30, 2026, 11:29 UTC (13:29 IST), during live cron execution testing.

What we observed and how we diagnosed it: A test cron entry scheduled for 29 11 (matching date -u) did not trigger, and ~/cron.log was not created. Running date && date -u && crontab -l confirmed that while our script records UTC timestamps (11:31 UTC), the server's system clock and cron daemon operate in local Israel Standard Time (13:31 IST).

Root cause: Scheduling the crontab entry using UTC hours caused a 2-hour offset relative to the server's local IST cron daemon (which would have run the production job at 16:00 IST, before the TASE market closes at 17:25 IST).

Fix applied: Adjusted the production crontab schedule from 0 16 * * 1-4 to 0 18 * * 1-4 (18:00 IST) and verified with a live test run (13:37 IST), which automatically produced raw/2026-11-30/1137.csv and logged Saved raw/2026-11-30/1137.csv to ~/cron.log.

Why this fix: Aligning the crontab trigger with the server's IST timezone ensures collection happens after TASE market close while the script itself continues naming all output directories and files strictly in UTC.
