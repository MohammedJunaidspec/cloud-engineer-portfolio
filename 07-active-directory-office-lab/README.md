# Project 07 — Small Office IT Setup with Active Directory

![Windows Server](https://img.shields.io/badge/Windows%20Server-2022-blue)
![Client](https://img.shields.io/badge/Client-Windows%2011-0078D6)
![AD](https://img.shields.io/badge/AD%20DS%20%7C%20DNS%20%7C%20DHCP%20%7C%20GPO-Configured-brightgreen)

## Scenario
**Al-Noor Trading** (fictional), a small company in Riyadh with HR, Finance and IT teams, needs a central IT setup:
- One place to manage users and passwords
- PCs that get their network settings automatically
- Department folders that **only that department** can open
- Security rules (password policy, USB block) applied **automatically** to every PC

I built the whole environment in VirtualBox on my laptop: a domain controller (**DC01**) and a domain-joined Windows 11 workstation (**PC01**).

## Results
| Test (logged in as `ALNOOR\sara.ali`, HR) | Result |
|---|---|
| PC gets IP automatically from DHCP | Pass: `192.168.10.100`, DNS suffix `alnoor.local` |
| PC joined to domain | Pass: `PC01` → `alnoor.local` |
| Domain user login on PC01 | Pass: "Sign in to: ALNOOR" |
| Weak password `Test@123` | Blocked: **rejected** by domain password policy |
| Password containing the user's name | Blocked: **rejected** (complexity rule) |
| Public drive mapped by GPO | Pass: **P:** appears automatically |
| HR share | Pass: Access allowed (member of `GG_HR`) |
| Finance share | Blocked: **"You do not have permission"** (least privilege) |
| `gpresult /r` | Pass: `Map-Drives` applied from `DC01.alnoor.local` |

## Architecture
```
            VirtualBox internal network "corpnet" — 192.168.10.0/24
 ┌───────────────────────────────────────┐        ┌────────────────────────────────┐
 │ DC01 — Windows Server 2022            │        │ PC01 — Windows 11 Enterprise   │
 │ 192.168.10.10 (static)                │◄──────►│ 192.168.10.100 (from DHCP)     │
 │ • AD DS  — domain alnoor.local        │        │ • Member of alnoor.local       │
 │ • DNS    — AD-integrated              │        │ • OU: AlNoor/Computers         │
 │ • DHCP   — scope .100 – .200          │        │ • Users log in with domain     │
 │ • File shares — HR, Finance, IT, Pub  │        │   accounts; GPOs applied       │
 │ • Group Policy                        │        └────────────────────────────────┘
 │ + NAT adapter (internet for updates)  │
 └───────────────────────────────────────┘
```

### AD structure
```
alnoor.local
├── Default Domain Policy        → password & lockout policy
└── AlNoor (OU)                  → GPO: Map-Drives (P: = \\DC01\Public)
    ├── Computers                → GPO: Block-USB-Storage   (PC01)
    ├── HR        → Sara Ali, Omar Khan        → GG_HR
    ├── Finance   → Fatima Noor, Yousef Saleh  → GG_Finance
    └── IT        → Ahmed Hassan, Junaid Admin → GG_IT
```

---

## Build Steps

### 1. Domain controller basics
```powershell
New-NetIPAddress -InterfaceAlias "Ethernet" -IPAddress 192.168.10.10 -PrefixLength 24
Set-DnsClientServerAddress -InterfaceAlias "Ethernet" -ServerAddresses 192.168.10.10
Set-TimeZone -Id "Arab Standard Time"
Rename-Computer -NewName DC01 -Restart
```

### 2. Active Directory + DNS
```powershell
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
Install-ADDSForest -DomainName alnoor.local -InstallDns
```

### 3. DHCP
```powershell
Install-WindowsFeature DHCP -IncludeManagementTools
Add-DhcpServerInDC -DnsName dc01.alnoor.local -IPAddress 192.168.10.10
Add-DhcpServerv4Scope -Name "Corpnet" -StartRange 192.168.10.100 -EndRange 192.168.10.200 -SubnetMask 255.255.255.0
Set-DhcpServerv4OptionValue -ScopeId 192.168.10.0 -DnsServer 192.168.10.10 -DnsDomain alnoor.local
```
![DHCP scope](screenshots/01-dhcp-scope.png)

### 4. OUs, groups and users
Created with PowerShell and *Active Directory Users and Computers*. Full script: [`scripts/create-ad-structure.ps1`](scripts/create-ad-structure.ps1)

![Users and groups](screenshots/02-users-groups.png)

### 5. File shares with least-privilege permissions
Each department share has **both** share permissions and NTFS permissions, with **inheritance removed**, so only that department's group can open it.
```powershell
New-SmbShare -Name HR -Path C:\Shares\HR -FullAccess "ALNOOR\GG_HR","ALNOOR\Domain Admins"
icacls "C:\Shares\HR" /inheritance:r /grant "ALNOOR\GG_HR:(OI)(CI)M" /grant "Administrators:(OI)(CI)F" /grant "SYSTEM:(OI)(CI)F"
```
> **Finding:** before removing inheritance, `icacls` showed `BUILTIN\Users` could read the HR folder, which means **every employee could read HR files**. Removing inheritance fixed it.

![File shares and NTFS](screenshots/03-file-shares-ntfs.png)

### 6. Group Policy
| GPO | Linked to | Settings |
|---|---|---|
| Default Domain Policy | Domain | Min length **12**, complexity **on**, max age **90 days**, min age **1 day**, history **24**, lockout after **5** attempts for **30 min** |
| Map-Drives | AlNoor OU | Maps **P:** → `\\DC01\Public` for all staff |
| Block-USB-Storage | AlNoor/Computers OU | *All Removable Storage classes: Deny all access* |

![Password policy](screenshots/04-password-policy.png)
![GPOs linked](screenshots/05-gpos-linked.png)

### 7. Client: join PC01 to the domain
```powershell
ipconfig                      # 192.168.10.100 from DHCP
ping alnoor.local             # DNS resolves the domain
# sysdm.cpl → Change → Domain: alnoor.local → ALNOOR\Administrator
Get-ADComputer PC01 | Move-ADObject -TargetPath "OU=Computers,OU=AlNoor,DC=alnoor,DC=local"   # on DC01
```
![PC01 IP from DHCP](screenshots/06-pc01-dhcp-ip.png)
![Domain joined](screenshots/07-domain-joined.png)
![PC01 in OU](screenshots/08-pc01-in-ou.png)

---

## Validation (tested as `ALNOOR\sara.ali`)
**Password policy rejects a weak password**
![Password rejected](screenshots/09-password-rejected.png)

**Domain login and mapped drive**
![Domain user login](screenshots/10-domain-user-login.png)
![Drive mapped](screenshots/11-drive-mapped.png)

**Least privilege: HR user can't open Finance**
![Shares](screenshots/12-shares-list.png)
![Finance denied](screenshots/13-finance-denied.png)

**Group Policy applied from the DC**
![gpresult](screenshots/14-gpresult-user.png)
![gpresult groups](screenshots/15-gpresult-groups.png)

---

## Troubleshooting Runbooks
| # | Problem | Root cause |
|---|---|---|
| [RB-01](runbooks/RB-01-dhcp-169-254.md) | Client gets `169.254.x.x` | DC01 / DHCP server not running |
| [RB-02](runbooks/RB-02-domain-join-password.md) | Domain join: "user name or password is incorrect" | Wrong account / unknown admin password |
| [RB-03](runbooks/RB-03-move-adobject-error.md) | `Move-ADObject`: "parent is uninstantiated or deleted" | Typo in OU path (`Computer` vs `Computers`) |
| [RB-04](runbooks/RB-04-password-complexity.md) | Strong password rejected | Complexity rule blocks the user's own name |

## Lab Environment Notes
- Host: HP laptop, 8 GB RAM (≈6 GB usable), VirtualBox
- DC01: 2 GB RAM · PC01: 3 GB RAM. Windows 11 needs 4 GB during setup, so I used the `LabConfig\BypassRAMCheck` registry key in setup (**lab use only**)
- Running both VMs together is tight on 8 GB, so I always started **DC01 first**, then PC01

## Key Learnings
- How AD DS, DNS and DHCP depend on each other: no DC = no IP, no DNS, no domain login
- **OU design matters:** a GPO only applies to objects inside the OU it's linked to
- Share + NTFS permissions together, with inheritance removed, give real least privilege
- Reading error messages carefully (169.254, "parent is uninstantiated", complexity rules) is most of troubleshooting
- Verify with tools (`ipconfig`, `gpresult /r`, `Get-ADComputer`), don't assume

---
**Author:** Mohammed Junaid · [LinkedIn](https://www.linkedin.com/in/mohammed-junaid-221b7323b) · [GitHub](https://github.com/MohammedJunaidspec)
