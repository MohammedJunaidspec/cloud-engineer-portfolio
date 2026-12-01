#!/usr/bin/env bash
# =============================================================
# backup.sh - Daily compressed backup with retention
# Project 04 - RHEL Server Build, Hardening & Bash Automation
# Author: Mohammed Junaid
# Usage : sudo ./backup.sh
# Cron  : 0 2 * * * /opt/scripts/backup.sh   (every night at 02:00)
# =============================================================

set -euo pipefail

SOURCES=("/etc" "/data" "/var/www/html")   # folders to back up
BACKUP_DIR="/backup"
RETENTION_DAYS=7
LOG_FILE="/var/log/backup.log"
DATE=$(date +%Y-%m-%d_%H-%M)
HOST=$(hostname -s)
ARCHIVE="${BACKUP_DIR}/${HOST}_backup_${DATE}.tar.gz"

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') | $1" | tee -a "$LOG_FILE"; }

if [ "$EUID" -ne 0 ]; then
  echo "Please run as root (sudo)."; exit 1
fi

mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"

# Keep only folders that exist
EXISTING=()
for src in "${SOURCES[@]}"; do
  if [ -d "$src" ]; then EXISTING+=("$src"); else log "SKIP: $src does not exist"; fi
done

if [ ${#EXISTING[@]} -eq 0 ]; then
  log "ERROR: nothing to back up"; exit 1
fi

log "START: backing up ${EXISTING[*]}"
tar -czpf "$ARCHIVE" "${EXISTING[@]}" 2>>"$LOG_FILE"

# Verify archive
if tar -tzf "$ARCHIVE" > /dev/null 2>&1; then
  SIZE=$(du -h "$ARCHIVE" | cut -f1)
  sha256sum "$ARCHIVE" > "${ARCHIVE}.sha256"
  log "SUCCESS: $ARCHIVE ($SIZE) verified"
else
  log "ERROR: archive verification failed"
  logger -t backup "Backup FAILED on $HOST"
  exit 1
fi

# Retention - delete backups older than N days
DELETED=$(find "$BACKUP_DIR" -name "${HOST}_backup_*.tar.gz*" -mtime +"$RETENTION_DAYS" -print -delete | wc -l)
log "RETENTION: removed $DELETED old file(s) older than $RETENTION_DAYS days"
log "END"
