# Project 06 — Cloud Migration Plan for a Riyadh Healthcare Company

![Type](https://img.shields.io/badge/Type-Solution%20Design-blue)
![Cloud](https://img.shields.io/badge/Target-OCI%20Riyadh%20%2B%20Jeddah-red)
![Compliance](https://img.shields.io/badge/Compliance-PDPL%20%7C%20NCA%20ECC%2FCCC-green)

> A consulting-style migration plan for a fictional company. The company, server list and on-premises costs are scenario assumptions. Cloud regions and regulations reflect the situation in **December 2026**.

---

## 1. Executive summary
**Al-Nakheel Medical Clinics** (fictional) runs 3 clinics in Riyadh from a small server room with **10 ageing servers**. The hardware is due for replacement, backups go to tape, and there is no disaster recovery.

**Recommendation:** migrate to **Oracle Cloud Infrastructure (OCI)** with **Riyadh (me-riyadh-1) as the primary region** and **Jeddah (me-jeddah-1) for disaster recovery**. Both regions are inside Saudi Arabia, so patient data never leaves the Kingdom.

| Outcome | Before | After |
|---|---|---|
| Yearly infrastructure cost | ≈ SAR 80,000 | **≈ SAR 33,500 (≈ 58% lower)** |
| Disaster recovery | None | **Second region in Jeddah (RTO 4 h, RPO 1 h)** |
| Backups | Weekly tape, stored on site | **Automated daily, copied to another city** |
| Data location | Server room in Riyadh | **Riyadh + Jeddah, in-Kingdom only** |
| Migration time | — | **≈ 9 weeks in 4 waves (+3 weeks buffer)** |

---

## 2. Current state (on-premises inventory)
| # | Server | Role | OS | vCPU / RAM | Storage | Criticality | Data sensitivity |
|---|---|---|---|---|---|---|---|
| 1 | WEB01 | Patient portal (appointments) | RHEL 8 | 2 / 8 GB | 100 GB | High | Personal data |
| 2 | APP01 | Clinic management app (Java) | RHEL 8 | 4 / 16 GB | 100 GB | High | Health data |
| 3 | DB01 | Oracle DB 19c for the clinic system | Oracle Linux 8 | 4 / 32 GB | 500 GB | **Critical** | **Health data** |
| 4 | DB02 | MySQL for the patient portal | RHEL 8 | 2 / 8 GB | 100 GB | High | Personal data |
| 5 | FS01 | File server (scanned documents, X-ray images) | Windows 2016 | 2 / 8 GB | 2 TB | Medium | **Health data** |
| 6 | MAIL01 | Exchange 2013 email | Windows 2012 R2 | 4 / 16 GB | 300 GB | Medium | Internal |
| 7 | DC01 | Active Directory, DNS | Windows 2016 | 2 / 4 GB | 60 GB | **Critical** | Internal |
| 8 | ERP01 | Accounting software (vendor licence tied to hardware) | Windows 2016 | 2 / 8 GB | 200 GB | Medium | Financial |
| 9 | BKP01 | Backup server with a tape drive | Windows 2012 R2 | 2 / 8 GB | 4 TB | Medium | All |
| 10 | PRN01 | Print server | Windows 2012 R2 | 1 / 4 GB | 40 GB | Low | None |

**Problems today:** Windows 2012 R2 and Exchange 2013 are out of support, the hardware is 6 years old, there is a single server room with no DR, and restoring from tape takes days.

---

## 3. Requirements
| Area | Requirement | Source |
|---|---|---|
| Data residency | Patient (health) and personal data must stay in Saudi Arabia | PDPL + company policy |
| Security | Encryption, access control, logging, backup, vulnerability management | NCA ECC / CCC (adopted as best practice) |
| Availability | Clinic system available during clinic hours (07:00–23:00) | Business |
| Recovery | **RTO 4 hours, RPO 1 hour** for the clinic system and database | Business |
| Cost | Lower total cost than a hardware refresh | Management |
| Skills | Small IT team of 2, so prefer managed services | IT team |

---

## 4. Provider and region comparison (in-Kingdom regions)
| Provider | Region(s) in KSA | Status (Dec 2026) | Notes for this design |
|---|---|---|---|
| **Oracle Cloud (OCI)** | **Riyadh (me-riyadh-1), Jeddah (me-jeddah-1)** | **Live** | Two in-Kingdom regions → in-country DR. Strong fit for an existing Oracle database |
| Microsoft Azure | Saudi Arabia East (Eastern Province) | Newly launched (announced for Nov 2026) | 3 availability zones. Check that every needed service is available |
| Google Cloud | Dammam (me-central2) | Live | One region in KSA |
| AWS | Saudi Arabia region | Announced for Dec 2026 | Not yet usable when this plan was written |

### Decision: OCI Riyadh + Jeddah
1. **Two Saudi regions**, so a disaster-recovery copy can sit in another city without leaving the Kingdom.
2. The clinic system already runs **Oracle Database**, so moving it to OCI's managed database service is the lowest-risk path.
3. Low data-out costs (the first 10 TB per month of outbound traffic is free) and free IPSec VPN.
4. The team has OCI skills (OCI Foundations + OCI Architect certified).

**Trade-off:** each OCI Saudi region has **one availability domain**. High availability inside Riyadh uses **fault domains** (separate hardware racks), and protection against a full-region outage comes from **Jeddah DR**.

---

## 5. Migration strategy (6Rs)
| Server | Strategy | Target | Why |
|---|---|---|---|
| WEB01 | **Rehost** | 2 × OCI Compute (E4.Flex) behind a load balancer | Same app, more resilient |
| APP01 | **Rehost** | 2 × OCI Compute in different fault domains | Fast move with no code changes |
| DB01 | **Replatform** | OCI Base Database Service (Oracle 19c) | Managed patching and automated backups |
| DB02 | **Replatform** | OCI MySQL HeatWave (managed MySQL) | No DB server to maintain |
| FS01 | **Replatform** | OCI Object Storage (Standard for recent files, Archive for older X-rays) | Cheaper, durable, lifecycle rules |
| MAIL01 | **Repurchase** | SaaS email (e.g. Microsoft 365), *only after confirming an in-Kingdom data residency option* | Exchange 2013 is out of support |
| DC01 | **Retain + extend** | Keep DC01 on site, add DC02 on OCI | Clinics still need local logons |
| ERP01 | **Retain** (review in phase 2) | Stays on site | Vendor licence tied to hardware |
| BKP01 | **Retire** | Replaced by OCI native backups + cross-region copy | No more tapes |
| PRN01 | **Retire** | Direct IP printing at each clinic | Not needed |

**Summary:** 2 Rehost · 3 Replatform · 1 Repurchase · 2 Retain · 2 Retire · 0 Refactor

---

## 6. Target architecture
```mermaid
flowchart LR
    subgraph Clinics["3 Clinics in Riyadh"]
        U[Staff PCs] --- DC1[DC01 on-prem<br/>AD / DNS]
        U --- ERP[ERP01 retained]
    end

    Internet((Patients<br/>Internet)) --> WAF[OCI WAF]

    subgraph RUH["OCI Riyadh — me-riyadh-1 (Primary)"]
        subgraph VCN["VCN 10.10.0.0/16"]
            subgraph PUB["Public subnet"]
                LB[Flexible Load Balancer]
            end
            subgraph APPS["Private app subnet"]
                W1[WEB-1 · FD1] 
                W2[WEB-2 · FD2]
                A1[APP-1 · FD1]
                A2[APP-2 · FD2]
                DC2[DC02 · Windows]
            end
            subgraph DATA["Private data subnet"]
                ODB[(Oracle Base DB<br/>clinic system)]
                MDB[(MySQL HeatWave<br/>portal)]
            end
        end
        OS[(Object Storage<br/>docs + X-rays)]
        BAS[Bastion service]
        MON[Monitoring · Logging · Cloud Guard]
    end

    subgraph JED["OCI Jeddah — me-jeddah-1 (DR)"]
        DRB[(Backup copies<br/>DB + volumes)]
        DROS[(Replicated<br/>Object Storage)]
        PL[Pilot-light VMs<br/>stopped]
    end

    WAF --> LB
    LB --> W1 & W2
    W1 & W2 --> A1 & A2
    A1 & A2 --> ODB
    W1 & W2 --> MDB
    A1 & A2 --> OS
    Clinics == "IPSec VPN (redundant tunnels)" ==> VCN
    DC1 -. AD replication .- DC2
    ODB -. hourly backups .-> DRB
    OS -. cross-region replication .-> DROS
```

### Key design points
- **Network:** one VCN with public, app and data subnets. Only the load balancer is public; all servers have **private IPs only**.
- **Admin access:** through the **OCI Bastion service**, not public SSH or RDP.
- **Security lists / NSGs:** LB → web (443), web → app (8080), app → Oracle DB (1521), web → MySQL (3306), VPN → DC02 (AD ports). Everything else is denied.
- **Identity:** compartments for `network`, `apps`, `data` and `security`, IAM groups with least-privilege policies, and MFA for all console users.
- **Encryption:** encryption at rest with customer-managed keys in **OCI Vault**, and TLS in transit.
- **Monitoring:** alarms for CPU, disk, DB and LB health → Notifications (email to the IT team). **Cloud Guard** turned on.

---

## 7. Security and compliance mapping
| Requirement | How the design meets it |
|---|---|
| **PDPL:** protect personal data with technical measures | Encryption at rest (Vault keys) and in transit, private subnets, access logging |
| **Data residency** | Only the Riyadh and Jeddah regions are used, enforced with an OCI policy and budget alerts per region |
| **NCA ECC: identity and access** | IAM groups, least privilege, MFA, Bastion instead of open admin ports |
| **NCA ECC: logging and monitoring** | OCI Audit (on by default), Logging, Cloud Guard, alarms |
| **NCA ECC: backup and recovery** | Automated daily backups, hourly DB backups, cross-region copy to Jeddah, quarterly restore tests |
| **NCA ECC: vulnerability management** | OS Management for patching, Vulnerability Scanning service on compute |
| **NCA CCC: cloud tenant duties** | Shared-responsibility matrix documented, encryption keys controlled by the company |

> The NCA's Cloud Cybersecurity Controls were updated as **CCC-2:2024**. A real project would need a compliance specialist to confirm which controls apply based on data classification.

---

## 8. Cost estimate
### OCI monthly estimate (USD, list prices)
| Item | Sizing | Monthly (USD) |
|---|---|---|
| Web servers | 2 × E4.Flex, 1 OCPU, 8 GB | 54.02 |
| App servers | 2 × E4.Flex, 2 OCPU, 16 GB | 108.04 |
| DC02 (Windows) | 1 × E4.Flex, 1 OCPU, 8 GB + Windows licence | 94.17 |
| Oracle Base Database (SE, licence included) | 2 OCPU | ≈ 313.90 |
| MySQL HeatWave (portal) | Small shape | ≈ 60.00 |
| Block volumes | 6 × 100 GB, balanced | 25.50 |
| Object Storage, Standard | 1 TB (recent documents) | 26.11 |
| Object Storage, Archive | 1 TB (old X-rays) | 2.66 |
| Backups (primary) | ≈ 1 TB | 26.11 |
| DR copies in Jeddah | ≈ 1 TB + 4 stopped boot volumes | 34.61 |
| Load balancer, VPN, Bastion, Audit, Cloud Guard | Flexible LB (10 Mbps), IPSec VPN | 0.00 |
| **Total** | | **≈ USD 745 / month ≈ SAR 2,794 / month ≈ SAR 33,500 / year** |

*Rates used: E4.Flex $0.025 per OCPU-hour and $0.0015 per GB RAM-hour, 730 hours per month, 1 USD = 3.75 SAR. Database and MySQL lines are approximate. Final figures must be checked in the [OCI Cost Estimator](https://www.oracle.com/cloud/costestimator.html).*

### On-premises (5-year hardware refresh, scenario assumptions)
| Item | Yearly (SAR) |
|---|---|
| 3 new servers + storage (SAR 180,000 over 5 years) | 36,000 |
| Power and cooling | 18,000 |
| Hardware support contracts | 20,000 |
| Tapes and off-site storage | 6,000 |
| **Total** | **≈ 80,000** |

**Result:** ≈ **SAR 46,500 saved per year (≈ 58%)**, plus DR that the company doesn't have today. Software licences and email are excluded from both sides.

**Cost controls:** budgets with alerts at 80% and 100%, tagging by clinic and environment, rightsizing after 30 days, and scheduled shutdown of non-production VMs.

---

## 9. Migration plan (≈ 9 weeks, 4 waves + 3 weeks buffer)
```mermaid
gantt
    title Migration timeline
    dateFormat  YYYY-MM-DD
    axisFormat  %d %b
    section Wave 0 - Foundation
    Tenancy / compartments / IAM / VCN / VPN / Bastion :w0, 2027-01-03, 14d
    section Wave 1 - Low risk
    Object Storage migration (FS01)            :w1a, after w0, 7d
    DC02 in OCI + AD replication               :w1b, after w0, 7d
    section Wave 2 - Portal
    MySQL HeatWave + data migration (DB02)     :w2a, after w1a, 7d
    Web servers + Load Balancer + WAF (WEB01)  :w2b, after w2a, 7d
    section Wave 3 - Clinic system
    Oracle DB migration (DB01, Data Pump)      :w3a, after w2b, 10d
    App servers (APP01) + cutover weekend      :w3b, after w3a, 4d
    section Wave 4 - Close-out
    DR setup in Jeddah + restore test          :w4a, after w3b, 7d
    Retire BKP01, PRN01 · decommission         :w4b, after w4a, 7d
```

**How each wave is run:** plan → migrate a copy → test with clinic staff → cut over at the weekend (Friday) → keep the old server **powered off but intact for 2 weeks** → decommission.

---

## 10. Risks and rollback
| Risk | Impact | Mitigation | Rollback |
|---|---|---|---|
| Database migration takes longer than the cutover window | High | Rehearse Data Pump export/import twice, measure the time | Point the app back to DB01 (kept intact for 2 weeks) |
| VPN outage cuts clinics off from the clinic system | High | Two redundant IPSec tunnels, plan FastConnect in phase 2 | Use the backup internet line at each clinic |
| Staff can't log on after AD changes | Medium | DC01 stays on site, DC02 is extra, not a replacement | Keep DC01 as the primary |
| Costs higher than estimated | Medium | Budgets and alerts from day 1, rightsizing review at 30 days | Scale shapes down (Flex shapes resize easily) |
| Email provider can't keep data in KSA | Medium | Confirm data residency before buying | Keep Exchange on site until a compliant option exists |

---

## 11. Disaster recovery (Riyadh → Jeddah)
| Component | Method | RPO | RTO |
|---|---|---|---|
| Oracle DB | Hourly backups copied to Jeddah, restore to a new DB system | 1 h | ≈ 3 h |
| App and web VMs | Pilot light: boot volumes replicated, VMs started on failover | 24 h (stateless) | ≈ 1 h |
| Documents and X-rays | Object Storage cross-region replication | Minutes | Immediate (read) |
| DNS | Public DNS record switched to the Jeddah load balancer | — | ≈ 15 min |

**DR test:** every quarter, restore the database in Jeddah, start the pilot-light VMs, check that the portal works, then document the results.

---

## 12. Next steps
1. Confirm data classification with the compliance team (PDPL and NCA).
2. Build Wave 0 (the landing zone) with **Terraform**, so it can be rebuilt and reviewed.
3. Run a **proof of concept**: the 3-tier web app in OCI Riyadh (see Project 08).
4. Get a final quote in the OCI Cost Estimator and approve the budget.

---

## 🧠 What I learned
- A migration starts with an **inventory and requirements**, not with technology
- The **6R framework** forces a clear decision for every server, and **Retire** and **Retain** are valid answers
- In Saudi Arabia, **data residency drives the region choice**. Two in-Kingdom regions make in-country DR possible
- An OCI region with one availability domain still gets high availability from **fault domains**, plus cross-region DR
- A good plan always includes **cost, risks and rollback**, not only the target architecture

---
**Author:** Mohammed Junaid · OCI Foundations & OCI Architect Associate · [LinkedIn](https://www.linkedin.com/in/mohammed-junaid-221b7323b) · [GitHub](https://github.com/MohammedJunaidspec)
