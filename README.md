# Linux Application Process Monitor

A Bash-based monitoring tool that tracks system health (CPU, memory, disk,
processes) and scans system logs for error patterns, generating
timestamped, severity-tagged incident reports. Runs automatically every
minute via cron.

## What it does

- **System metrics**: CPU usage, memory usage, disk usage on `/`, and active
  process count (including the top CPU consumer).
- **Log analysis**: Scans `/var/log/syslog` (or `/var/log/messages` as a
  fallback) for `error`, `failed`, `critical`, `warning`, and `denied`
  patterns using `grep` and `awk`.
- **3-tier alerting**: Every check is tagged `CRITICAL`, `WARNING`, or `INFO`
  based on configurable thresholds (see the top of `monitor.sh`).
- **Automated scheduling**: `setup.sh` installs a cron job so `monitor.sh`
  runs every 60 seconds with zero manual intervention.

## Files

| File | Purpose |
|---|---|
| `monitor.sh` | Core script — runs all checks and writes to `logs/incident_report.log` |
| `setup.sh` | One-time setup — installs the cron job that runs `monitor.sh` every minute |
| `logs/incident_report.log` | Generated automatically — the actual incident report (not committed) |
| `logs/cron.log` | Generated automatically — raw output/errors from cron runs |

## Setup

```bash
git clone https://github.com/YOUR-USERNAME/linux-process-monitor.git
cd linux-process-monitor
chmod +x monitor.sh setup.sh
./setup.sh
```

`setup.sh` will:
1. Verify `crontab` is installed (and tell you how to install it if not).
2. Make `monitor.sh` executable.
3. Add a cron entry to run it every minute.
4. Skip re-adding the entry if it's already installed (safe to re-run).

If `crontab` isn't installed:
```bash
# Debian/Ubuntu
sudo apt-get install cron && sudo service cron start

# RHEL/CentOS
sudo yum install cronie && sudo systemctl start crond
```

## Running it manually (without cron)

```bash
./monitor.sh
cat logs/incident_report.log
```

## Sample output

```
[2026-06-18 06:14:36] [INFO] ----- Monitor run started -----
[2026-06-18 06:14:37] [INFO] CPU usage normal at 26.7%
[2026-06-18 06:14:37] [INFO] Memory usage normal at 5.5%
[2026-06-18 06:14:37] [INFO] Disk usage normal at 47% on /
[2026-06-18 06:14:37] [INFO] Active processes: 58. Top consumer: nginx 2.5% CPU
[2026-06-18 06:14:37] [CRITICAL] Found 3 error/critical/failed entries in /var/log/syslog
[2026-06-18 06:14:37] [WARNING] Found 1 warning/denied entries in /var/log/syslog
[2026-06-18 06:14:37] [INFO] ----- Monitor run completed -----
```

## Configuration

Thresholds are set as variables at the top of `monitor.sh`:

```bash
CPU_CRITICAL=90   CPU_WARNING=70
MEM_CRITICAL=90   MEM_WARNING=75
DISK_CRITICAL=90  DISK_WARNING=80
```

Adjust these to match your environment.

## Removing the cron job

```bash
crontab -l | grep -v '# linux-process-monitor' | crontab -
```

## How it was tested

Before being added to this repo, `monitor.sh` was run in a live Linux
environment and validated against:
- Normal system conditions (all checks return `INFO`).
- A seeded log file containing known `error`/`critical`/`warning` strings,
  confirming the script correctly classifies and counts them.
- A missing-log scenario, confirming the script degrades gracefully instead
  of crashing.

`setup.sh` was tested for:
- Missing `crontab` binary (fails with a clear install instruction instead
  of falsely reporting success).
- Successful cron installation (verified via `crontab -l`).
- Idempotency — running it twice does not create duplicate cron entries.
