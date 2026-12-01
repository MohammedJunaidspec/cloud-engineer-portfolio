# Project 04 — RHEL Server Build, Hardening & Bash Automation

![Linux](https://img.shields.io/badge/OS-CentOS%20Stream%209%20%7C%20RHEL%209-red)
![Bash](https://img.shields.io/badge/Scripting-Bash-green)
![Security](https://img.shields.io/badge/Audit%20score-61%25%20→%20100%25-brightgreen)

## 📌 Problem
A company in Riyadh needs a new Linux web server that is **secure from day one**, **backed up automatically** and **monitored without manual checks**. Banks, government and telecom organisations in KSA run RHEL-based servers and follow frameworks such as the NCA Essential Cybersecurity Controls (ECC) and CIS Benchmarks.

## 🏆 Result
**Security audit score: 61% → 83% → 100% (18/18 checks passing)**

| Area | Before | After |
|---|---|---|
| Audit score (`harden_audit.sh`) | 61% (11/18) | **100% (18/18)** |
| Root SSH login | Allowed | **Denied** |
| SSH authentication | Password | **Key-only (ed25519)** |
| Firewall services | cockpit, dhcpv6-client, ssh | **http, ssh only** |
| Brute-force protection | None | **fail2ban: ban after 3 failures for 1 hour** |
| File-change auditing | None | **auditd watches /etc/passwd and sshd_config** |
| Password policy | No expiry, no length rule | **90-day max age, 12+ characters, 3 character classes** |
| App storage | None | **LVM `/data`, grown 4.0G → 4.5G online** |
| Backups | None | **Nightly, verified with SHA-256, 7-day retention** |
| Monitoring | Manual | **Hourly automated health check** |

## 🏗️ Architecture
```
 Laptop (Windows 11)                VirtualBox VM: srv-web01 (CentOS Stream 9)
 ┌──────────────┐  SSH key :22     ┌────────────────────────────────────────┐
 │ PowerShell   │ ───────────────► │ firewalld: allow ssh + http only       │
 │ Chrome       │  HTTP :80        │ SELinux: Enforcing | fail2ban | auditd │
 └──────────────┘ ───────────────► │ Nginx  → /usr/share/nginx/html         │
   192.168.56.1                    │ LVM    → vg_data/lv_data → /data       │
                                   │ cron   → health_check.sh (hourly)      │
                                   │          backup.sh (02:00 daily)       │
                                   │ /backup (root-only, 7-day retention)   │
                                   └────────────────────────────────────────┘
                                     192.168.56.101 (host-only network)
```

## 🧰 Lab setup
| Item | Value |
|---|---|
| Host | HP laptop, Windows 11, VirtualBox |
| VM | CentOS Stream 9, kernel 5.14.0-769, 20 GB OS disk + **5 GB data disk** |
| Network | Adapter 1: NAT (internet) · Adapter 2: Host-only (SSH/HTTP from Windows) |
| Users | `MohammedJunaid` (admin, wheel), `sara` (devops), `ahmed` (webadmins) |

---

## Step 0 — Baseline audit
```bash
sudo mkdir -p /opt/scripts
sudo cp scripts/*.sh /opt/scripts/ && sudo chmod 750 /opt/scripts/*.sh
sudo /opt/scripts/harden_audit.sh | tee ~/audit_before.txt
```
Result: **61% (11 PASS / 7 FAIL)**. Failing checks: 4 SSH settings, password age, password length, fail2ban.

![Audit before](screenshots/01-audit-before.png)

## Step 1 — Base setup
```bash
sudo hostnamectl set-hostname srv-web01
sudo timedatectl set-timezone Asia/Riyadh
sudo nmcli con mod "Wired connection 1" ipv4.method manual ipv4.addresses 192.168.56.101/24
sudo nmcli con up "Wired connection 1"
sudo dnf update -y && sudo dnf install -y epel-release
sudo dnf install -y vim wget curl tar bash-completion policycoreutils-python-utils
sudo reboot        # new kernel installed by the update
```

## Step 2 — Users, groups and least-privilege sudo
```bash
sudo groupadd devops && sudo groupadd webadmins
sudo useradd -m -G devops -c "Sara - DevOps" sara
sudo useradd -m -G webadmins -c "Ahmed - Web Admin" ahmed
sudo chage -d 0 ahmed                                  # force password change at first login
echo '%webadmins ALL=(root) /usr/bin/systemctl restart nginx, /usr/bin/systemctl status nginx' | \
  sudo tee /etc/sudoers.d/webadmins
sudo chmod 440 /etc/sudoers.d/webadmins && sudo visudo -c
```
Web admins can **only** restart and check Nginx. Nothing else.

## Step 3 — SSH key login and lockdown
On Windows:
```powershell
ssh-keygen -t ed25519 -C "junaid@laptop"
type $env:USERPROFILE\.ssh\id_ed25519.pub | ssh MohammedJunaid@192.168.56.101 "mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
```
On the server (only **after** key login works):
```bash
sudo tee /etc/ssh/sshd_config.d/01-hardening.conf <<'EOF'
PermitRootLogin no
PasswordAuthentication no
PermitEmptyPasswords no
MaxAuthTries 3
ClientAliveInterval 300
ClientAliveCountMax 2
X11Forwarding no
AllowGroups wheel devops webadmins
EOF
sudo sshd -t && sudo systemctl restart sshd
```
> **Why `01-`?** In OpenSSH the **first** value read wins, and RHEL 9 includes `sshd_config.d/*.conf` in alphabetical order. A low number makes sure these settings take priority.

Result: score **61% → 83%**, and `ssh root@...` → `Permission denied`.

![SSH hardening](screenshots/05b-ssh-hardening.png)

## Step 4 — LVM storage with an online resize
```bash
sudo pvcreate /dev/sdb
sudo vgcreate vg_data /dev/sdb
sudo lvcreate -n lv_data -L 4G vg_data
sudo mkfs.xfs /dev/vg_data/lv_data
sudo mkdir /data
echo '/dev/vg_data/lv_data  /data  xfs  defaults  0 0' | sudo tee -a /etc/fstab
sudo mount -a && sudo findmnt --verify
sudo lvextend -r -L +500M /dev/vg_data/lv_data      # 4.0G → 4.5G while mounted
```
![LVM](screenshots/06-lvm.png)

## Step 5 — Firewall
```bash
sudo firewall-cmd --permanent --add-service=http
sudo firewall-cmd --permanent --remove-service=cockpit
sudo firewall-cmd --permanent --remove-service=dhcpv6-client
sudo firewall-cmd --reload
```
Before: `cockpit dhcpv6-client ssh` → After: **`http ssh`**

## Step 6 — SELinux
```bash
sestatus                                  # enforcing (runtime and config)
sudo ausearch -m avc -ts today            # review denials
sudo restorecon -Rv /data                 # fix the label on the new filesystem
```
**Finding:** the new `/data` filesystem was `unlabeled_t`. I relabeled it to `default_t` with `restorecon` instead of disabling SELinux. The AVC denials I found (`switcheroo-control`, `msr`) were harmless hardware checks that don't apply inside a VM.

## Step 7 — fail2ban, auditd and password policy
```bash
sudo dnf install -y fail2ban
sudo tee /etc/fail2ban/jail.local <<'EOF'
[sshd]
enabled  = true
maxretry = 3
findtime = 10m
bantime  = 1h
EOF
sudo systemctl enable --now fail2ban

sudo auditctl -w /etc/passwd -p wa -k user_changes
sudo auditctl -w /etc/ssh/sshd_config -p wa -k ssh_changes
# (also saved to /etc/audit/rules.d/hardening.rules so they survive a reboot)

sudo sed -i 's/^PASS_MAX_DAYS.*/PASS_MAX_DAYS   90/' /etc/login.defs
sudo sed -i 's/^PASS_MIN_DAYS.*/PASS_MIN_DAYS   1/'  /etc/login.defs
sudo sed -i 's/^PASS_WARN_AGE.*/PASS_WARN_AGE   14/' /etc/login.defs
echo 'minlen = 12'  | sudo tee -a /etc/security/pwquality.conf
echo 'minclass = 3' | sudo tee -a /etc/security/pwquality.conf
sudo chage -M 90 -m 1 -W 14 sara        # same for ahmed and MohammedJunaid
```
Result: score **83% → 100%** 🎯

![Audit after](screenshots/09-audit-after.png)

## Step 8 — Nginx web server
```bash
sudo dnf install -y nginx && sudo systemctl enable --now nginx
sudo sed -i '/http {/a \    server_tokens off;' /etc/nginx/nginx.conf    # hide the version
sudo nginx -t && sudo systemctl reload nginx
curl -I http://localhost          # HTTP/1.1 200 OK, "Server: nginx" with no version
```
**Lesson learned:** running the `sed` append twice created a duplicate directive and `nginx -t` failed. I found it with `grep -n`, removed the extra line and re-tested. Commands like `sed .../a` and `tee -a` are **not idempotent**, so always check before re-running a config change.

![Nginx](screenshots/10-nginx-browser.png)

## Step 9 — Automation with cron
```bash
sudo crontab -l
# 0 * * * * /opt/scripts/health_check.sh --log > /dev/null 2>&1
# 0 2 * * * /opt/scripts/backup.sh > /dev/null 2>&1
```
Plus a logrotate policy for both logs (weekly, 4 rotations, compressed).

**Finding:** the first health check returned `ATTENTION NEEDED` because `mcelog.service` had failed. mcelog reads hardware machine-check errors, which a VM doesn't have, so I disabled it and the server went back to `HEALTHY`.

The backup archived `/etc` and `/data` (5.5 MB), verified it and wrote a SHA-256 checksum. `/backup` is `chmod 700`, so only root can open it.

![Backup](screenshots/12-backup.png)

## Step 10–11 — Final audit and security tests
| Test | Command | Result |
|---|---|---|
| Final audit | `harden_audit.sh` | ✅ 18/18, 100% |
| Root SSH blocked | `ssh root@192.168.56.101` | ✅ Permission denied |
| fail2ban bans | `fail2ban-client set sshd banip 192.168.56.99` | ✅ Banned IP listed |
| auditd records | `touch /etc/passwd` → `ausearch -k user_changes` | ✅ Logged with the real user (auid) |
| Web port open | `Test-NetConnection 192.168.56.101 -Port 80` | ✅ True |
| Closed port blocked | `Test-NetConnection 192.168.56.101 -Port 9090` | ✅ False |

![Security tests](screenshots/14-security-tests.png)

---

## 📂 Repository structure
```
04-rhel-hardening-automation/
├── README.md
├── scripts/
│   ├── health_check.sh     # CPU, memory, disk, failed services, failed SSH logins
│   ├── backup.sh           # tar.gz + verify + SHA-256 + 7-day retention
│   └── harden_audit.sh     # 18 read-only CIS-style checks with a score
└── screenshots/
```

## 🧠 What I learned
- Build a server from a fresh install to a hardened, production-style state
- **Order matters:** test SSH keys before disabling passwords, and take a snapshot before risky changes
- LVM lets you grow storage online with no downtime
- Keep SELinux enforcing and fix labels with `restorecon` instead of disabling it
- Defense in depth: firewalld + SELinux + fail2ban + auditd + key-only SSH
- Monitoring scripts are only useful if you **investigate what they find** (the mcelog case)
- Automation and auditing turn "I think it's secure" into **measurable proof**

## 🔗 Related
- Controls follow CIS Benchmark ideas and support NCA ECC areas such as access control, logging, backup and system hardening
- Other projects: [Portfolio home](../README.md)

---
**Author:** Mohammed Junaid · [LinkedIn](https://www.linkedin.com/in/mohammed-junaid-221b7323b) · [GitHub](https://github.com/MohammedJunaidspec)
