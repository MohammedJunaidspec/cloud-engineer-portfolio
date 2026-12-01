#!/usr/bin/env bash
# =============================================================
# health_check.sh - Server health report for RHEL/CentOS/Rocky
# Project 04 - RHEL Server Build, Hardening & Bash Automation
# Author: Mohammed Junaid
# Usage : sudo ./health_check.sh            (prints report)
#         sudo ./health_check.sh --log      (also writes to /var/log/health_check.log)
# =============================================================

DISK_THRESHOLD=80     # % disk usage that triggers an alert
MEM_THRESHOLD=85      # % memory usage that triggers an alert
LOG_FILE="/var/log/health_check.log"
ALERT=0

GREEN="\e[32m"; RED="\e[31m"; YELLOW="\e[33m"; NC="\e[0m"

section() { echo -e "\n${YELLOW}==== $1 ====${NC}"; }

report() {
  echo "============================================================"
  echo " SERVER HEALTH REPORT"
  echo " Host   : $(hostname)"
  echo " Date   : $(date '+%Y-%m-%d %H:%M:%S %Z')"
  echo " Uptime : $(uptime -p 2>/dev/null || uptime)"
  echo " OS     : $(grep PRETTY_NAME /etc/os-release | cut -d'"' -f2)"
  echo "============================================================"

  section "CPU LOAD"
  cores=$(nproc)
  load=$(cut -d' ' -f1 /proc/loadavg)
  echo "Cores: $cores | Load (1 min): $load"
  if awk -v l="$load" -v c="$cores" 'BEGIN{exit !(l > c)}'; then
    echo -e "${RED}ALERT: Load is higher than CPU cores${NC}"; ALERT=1
  else
    echo -e "${GREEN}OK${NC}"
  fi

  section "MEMORY"
  free -h
  mem_used=$(free | awk '/Mem:/ {printf "%d", $3/$2*100}')
  echo "Memory used: ${mem_used}%"
  if [ "$mem_used" -ge "$MEM_THRESHOLD" ]; then
    echo -e "${RED}ALERT: Memory above ${MEM_THRESHOLD}%${NC}"; ALERT=1
  else
    echo -e "${GREEN}OK${NC}"
  fi

  section "DISK USAGE"
  df -hP -x tmpfs -x devtmpfs
  while read -r usage mount; do
    pct=${usage%\%}
    if [ "$pct" -ge "$DISK_THRESHOLD" ]; then
      echo -e "${RED}ALERT: $mount is ${usage} full (limit ${DISK_THRESHOLD}%)${NC}"; ALERT=1
    fi
  done < <(df -hP -x tmpfs -x devtmpfs | awk 'NR>1 {print $5, $6}')

  section "FAILED SERVICES"
  failed=$(systemctl --failed --no-legend 2>/dev/null)
  if [ -z "$failed" ]; then
    echo -e "${GREEN}No failed services${NC}"
  else
    echo "$failed"; ALERT=1
  fi

  section "KEY SERVICES"
  for svc in sshd firewalld nginx crond fail2ban; do
    state=$(systemctl is-active "$svc" 2>/dev/null)
    printf "%-10s : %s\n" "$svc" "${state:-not-installed}"
  done

  section "TOP 5 PROCESSES BY MEMORY"
  ps -eo pid,user,%mem,%cpu,comm --sort=-%mem | head -n 6

  section "FAILED SSH LOGINS (last 24h)"
  journalctl -u sshd --since "24 hours ago" 2>/dev/null | grep -c "Failed password" || true

  echo
  if [ "$ALERT" -eq 1 ]; then
    echo -e "${RED}STATUS: ATTENTION NEEDED${NC}"
    logger -t health_check "ALERT: health check found issues on $(hostname)"
  else
    echo -e "${GREEN}STATUS: HEALTHY${NC}"
  fi
}

if [ "$1" == "--log" ]; then
  report | sed 's/\x1b\[[0-9;]*m//g' | tee -a "$LOG_FILE"
else
  report
fi
