#!/usr/bin/env bash
# =============================================================
# harden_audit.sh - CIS-style security audit (read-only)
# Project 04 - RHEL Server Build, Hardening & Bash Automation
# Author: Mohammed Junaid
# Usage : sudo ./harden_audit.sh
#         sudo ./harden_audit.sh > audit_after.txt
# Note  : This script ONLY checks. It changes nothing.
# =============================================================

PASS=0; FAIL=0
GREEN="\e[32m"; RED="\e[31m"; NC="\e[0m"

check() {
  # $1 = ID, $2 = description, $3 = command that returns 0 when compliant
  if eval "$3" > /dev/null 2>&1; then
    printf "${GREEN}[PASS]${NC} %-6s %s\n" "$1" "$2"; ((PASS++))
  else
    printf "${RED}[FAIL]${NC} %-6s %s\n" "$1" "$2"; ((FAIL++))
  fi
}

sshd_val() { sshd -T 2>/dev/null | grep -i "^$1 " | awk '{print $2}'; }

if [ "$EUID" -ne 0 ]; then echo "Run as root (sudo)."; exit 1; fi

echo "============================================================"
echo " HARDENING AUDIT - $(hostname) - $(date '+%Y-%m-%d %H:%M')"
echo "============================================================"

echo -e "\n--- SSH ---"
check "SSH-1" "Root login over SSH disabled"          '[ "$(sshd_val permitrootlogin)" == "no" ]'
check "SSH-2" "Password authentication disabled"      '[ "$(sshd_val passwordauthentication)" == "no" ]'
check "SSH-3" "MaxAuthTries is 4 or less"             '[ "$(sshd_val maxauthtries)" -le 4 ]'
check "SSH-4" "Empty passwords not permitted"         '[ "$(sshd_val permitemptypasswords)" == "no" ]'
check "SSH-5" "Idle timeout set (ClientAliveInterval)" '[ "$(sshd_val clientaliveinterval)" -gt 0 ] && [ "$(sshd_val clientaliveinterval)" -le 900 ]'

echo -e "\n--- Firewall & SELinux ---"
check "FW-1"  "firewalld is active"                   'systemctl is-active firewalld'
check "FW-2"  "firewalld enabled at boot"             'systemctl is-enabled firewalld'
check "SEL-1" "SELinux is Enforcing"                  '[ "$(getenforce)" == "Enforcing" ]'

echo -e "\n--- Accounts & Passwords ---"
check "ACC-1" "Only root has UID 0"                   '[ "$(awk -F: '\''$3==0'\'' /etc/passwd | wc -l)" -eq 1 ]'
check "ACC-2" "No accounts with empty passwords"      '[ -z "$(awk -F: '\''$2==""'\'' /etc/shadow)" ]'
check "ACC-3" "Password max age 90 days or less"      '[ "$(awk '\''/^PASS_MAX_DAYS/ {print $2}'\'' /etc/login.defs)" -le 90 ]'
check "ACC-4" "Minimum password length 12+"           'grep -Eq "^\s*minlen\s*=\s*(1[2-9]|[2-9][0-9])" /etc/security/pwquality.conf'

echo -e "\n--- Services & Files ---"
check "SRV-1" "fail2ban is active"                    'systemctl is-active fail2ban'
check "SRV-2" "Telnet server not installed"           '! rpm -q telnet-server'
check "SRV-3" "auditd is active"                      'systemctl is-active auditd'
check "FILE-1" "/etc/shadow permissions are 000 or 600" '[[ "$(stat -c %a /etc/shadow)" =~ ^(0|600)$ ]]'
check "FILE-2" "/etc/ssh/sshd_config is 600"          '[ "$(stat -c %a /etc/ssh/sshd_config)" == "600" ]'

echo -e "\n--- Updates ---"
check "UPD-1" "No pending security updates"           '! dnf -q updateinfo list --security 2>/dev/null | grep -q .'

TOTAL=$((PASS+FAIL))
SCORE=$(( PASS * 100 / TOTAL ))
echo
echo "============================================================"
echo " RESULT: $PASS PASS / $FAIL FAIL  |  Score: ${SCORE}%"
echo "============================================================"
