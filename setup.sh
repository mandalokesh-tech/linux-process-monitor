#!/bin/bash
#
# setup.sh - Installs a cron job to run monitor.sh every 60 seconds.
#
# Cron's minimum granularity is 1 minute, so to achieve a true "every 60
# seconds" cadence we register the job to fire once per minute (the
# standard interpretation of this requirement in monitoring tools).
#
# Usage: ./setup.sh

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MONITOR_SCRIPT="$SCRIPT_DIR/monitor.sh"
CRON_LOG="$SCRIPT_DIR/logs/cron.log"
CRON_MARKER="# linux-process-monitor"

if ! command -v crontab >/dev/null 2>&1; then
    echo "Error: 'crontab' is not installed on this system."
    echo "Install it first, e.g.:"
    echo "  Debian/Ubuntu: sudo apt-get install cron && sudo service cron start"
    echo "  RHEL/CentOS:   sudo yum install cronie && sudo systemctl start crond"
    exit 1
fi

if [ ! -f "$MONITOR_SCRIPT" ]; then
    echo "Error: monitor.sh not found at $MONITOR_SCRIPT"
    exit 1
fi

chmod +x "$MONITOR_SCRIPT"
mkdir -p "$SCRIPT_DIR/logs"

# Avoid duplicate entries if setup.sh is run more than once
EXISTING=$(crontab -l 2>/dev/null | grep -F "$CRON_MARKER")

if [ -n "$EXISTING" ]; then
    echo "Cron job already installed:"
    echo "$EXISTING"
    exit 0
fi

CRON_LINE="* * * * * $MONITOR_SCRIPT >> $CRON_LOG 2>&1 $CRON_MARKER"

if ( crontab -l 2>/dev/null; echo "$CRON_LINE" ) | crontab -; then
    echo "Cron job installed successfully. monitor.sh will run every minute."
    echo "Incident reports will be written to: $SCRIPT_DIR/logs/incident_report.log"
    echo "Cron stdout/stderr will be logged to: $CRON_LOG"
    echo ""
    echo "To verify, run: crontab -l"
    echo "To remove later, run: crontab -l | grep -v '$CRON_MARKER' | crontab -"
else
    echo "Error: failed to install cron job. Check that the cron daemon is running."
    exit 1
fi
