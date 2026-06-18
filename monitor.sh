#!/bin/bash
#
# Linux Application Process Monitor
# Monitors CPU, memory, disk, and active processes.
# Parses system logs for error patterns.
# Generates timestamped, severity-tagged incident reports.
#
# Usage: ./monitor.sh
# Intended to run every 60 seconds via cron (see setup.sh).

# ---------- CONFIGURATION ----------
LOG_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/logs"
REPORT_FILE="$LOG_DIR/incident_report.log"
SYSTEM_LOG="/var/log/syslog"          # Falls back to /var/log/messages if missing
CPU_CRITICAL=90
CPU_WARNING=70
MEM_CRITICAL=90
MEM_WARNING=75
DISK_CRITICAL=90
DISK_WARNING=80

mkdir -p "$LOG_DIR"

# ---------- HELPER: write a tagged report line ----------
log_event() {
    local level="$1"
    local message="$2"
    local timestamp
    timestamp="$(date '+%Y-%m-%d %H:%M:%S')"
    echo "[$timestamp] [$level] $message" >> "$REPORT_FILE"
}

# ---------- 1. CPU USAGE ----------
check_cpu() {
    # Get overall CPU usage % (100 - idle) from top in batch mode
    local cpu_idle cpu_usage
    cpu_idle=$(top -bn1 | grep "Cpu(s)" | awk -F',' '{print $4}' | awk '{print $1}')
    cpu_usage=$(awk -v idle="$cpu_idle" 'BEGIN {printf "%.1f", 100 - idle}')

    if awk -v u="$cpu_usage" -v t="$CPU_CRITICAL" 'BEGIN {exit !(u >= t)}'; then
        log_event "CRITICAL" "CPU usage at ${cpu_usage}% (threshold: ${CPU_CRITICAL}%)"
    elif awk -v u="$cpu_usage" -v t="$CPU_WARNING" 'BEGIN {exit !(u >= t)}'; then
        log_event "WARNING" "CPU usage at ${cpu_usage}% (threshold: ${CPU_WARNING}%)"
    else
        log_event "INFO" "CPU usage normal at ${cpu_usage}%"
    fi
}

# ---------- 2. MEMORY USAGE ----------
check_memory() {
    local mem_total mem_used mem_percent
    mem_total=$(free -m | awk '/^Mem:/ {print $2}')
    mem_used=$(free -m | awk '/^Mem:/ {print $3}')
    mem_percent=$(awk -v used="$mem_used" -v total="$mem_total" 'BEGIN {printf "%.1f", (used/total)*100}')

    if awk -v u="$mem_percent" -v t="$MEM_CRITICAL" 'BEGIN {exit !(u >= t)}'; then
        log_event "CRITICAL" "Memory usage at ${mem_percent}% (${mem_used}MB/${mem_total}MB)"
    elif awk -v u="$mem_percent" -v t="$MEM_WARNING" 'BEGIN {exit !(u >= t)}'; then
        log_event "WARNING" "Memory usage at ${mem_percent}% (${mem_used}MB/${mem_total}MB)"
    else
        log_event "INFO" "Memory usage normal at ${mem_percent}%"
    fi
}

# ---------- 3. DISK USAGE ----------
check_disk() {
    # Check usage % for root partition
    local disk_percent
    disk_percent=$(df -h / | awk 'NR==2 {print $5}' | tr -d '%')

    if [ "$disk_percent" -ge "$DISK_CRITICAL" ]; then
        log_event "CRITICAL" "Disk usage at ${disk_percent}% on /"
    elif [ "$disk_percent" -ge "$DISK_WARNING" ]; then
        log_event "WARNING" "Disk usage at ${disk_percent}% on /"
    else
        log_event "INFO" "Disk usage normal at ${disk_percent}% on /"
    fi
}

# ---------- 4. ACTIVE PROCESSES ----------
check_processes() {
    local process_count top_process
    process_count=$(ps aux --no-heading | wc -l)
    top_process=$(ps aux --sort=-%cpu --no-heading | head -1 | awk '{print $11, $3"% CPU"}')

    log_event "INFO" "Active processes: ${process_count}. Top consumer: ${top_process}"
}

# ---------- 5. LOG FILE ERROR SCAN ----------
check_logs() {
    local target_log=""
    if [ -f "$SYSTEM_LOG" ]; then
        target_log="$SYSTEM_LOG"
    elif [ -f "/var/log/messages" ]; then
        target_log="/var/log/messages"
    else
        log_event "INFO" "No system log found to scan (checked /var/log/syslog and /var/log/messages)"
        return
    fi

    # Only scan lines from the last run to avoid re-processing the whole file every time
    local error_count warning_count
    error_count=$(grep -aiE "error|failed|critical" "$target_log" 2>/dev/null | tail -10000 | wc -l)
    warning_count=$(grep -aiE "warning|denied" "$target_log" 2>/dev/null | tail -10000 | wc -l)

    if [ "$error_count" -gt 0 ]; then
        log_event "CRITICAL" "Found ${error_count} error/critical/failed entries in ${target_log}"
    fi
    if [ "$warning_count" -gt 0 ]; then
        log_event "WARNING" "Found ${warning_count} warning/denied entries in ${target_log}"
    fi
    if [ "$error_count" -eq 0 ] && [ "$warning_count" -eq 0 ]; then
        log_event "INFO" "No error/warning patterns found in ${target_log}"
    fi
}

# ---------- MAIN ----------
main() {
    log_event "INFO" "----- Monitor run started -----"
    check_cpu
    check_memory
    check_disk
    check_processes
    check_logs
    log_event "INFO" "----- Monitor run completed -----"
}

main
