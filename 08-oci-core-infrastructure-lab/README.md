# Project 08 — OCI Core Infrastructure Lab: Networking, Compute, Storage and Autonomous Database

![OCI](https://img.shields.io/badge/Cloud-Oracle%20Cloud%20Infrastructure-red)
![Region](https://img.shields.io/badge/Region-ca--toronto--1-blue)
![Services](https://img.shields.io/badge/VCN%20%7C%20Compute%20%7C%20Block%20%7C%20Object%20%7C%20ADB-Deployed-brightgreen)

## Scenario
Hands-on build of the core Oracle Cloud Infrastructure (OCI) services that a cloud engineer works with every day: networking, compute, block and object storage, and a managed database, all inside one compartment with least-privilege access.

The lab was completed in an **Oracle LiveLabs sandbox tenancy** (`testdrives`), where my user only had access to one assigned compartment with fixed service quotas. Several steps required working within those limits, which are documented under [Troubleshooting](#troubleshooting).

![OCI console](screenshots/01-console-home.png)

## Results
| Area | What was built | Result |
|---|---|---|
| Access | RSA 2048 SSH key pair generated on Windows | Pass |
| Networking | VCN `10.0.0.0/16`, public subnet `10.0.0.0/24`, internet gateway, route table, security lists | Pass |
| Compute | Oracle Linux 9.8 instance, `VM.Standard.E4.Flex` (1 OCPU, 16 GB) with a public IP | Pass: Running |
| Remote access | SSH from my Windows laptop with my own key (`opc` user) | Pass |
| Block storage | 50 GB block volume attached (paravirtualized), formatted XFS, mounted on `/data` | Pass |
| Object storage | Private bucket `project08-bucket` with an uploaded object | Pass |
| Database | Autonomous AI Database `project08-adb` (Lakehouse, 26ai) | Pass: Available |
| Automation | OCI CLI in Cloud Shell listing buckets and objects | Pass |

## Architecture
```
 Windows laptop (Riyadh)                 OCI region: ca-toronto-1   |   Compartment: LL261140-COMPARTMENT
 ┌──────────────────────┐                ┌──────────────────────────────────────────────────────────────┐
 │ PowerShell           │   SSH :22      │  VCN 10.0.0.0/16                                             │
 │ ssh -i oci_lab_key   │ ─────────────► │  ┌────────────────────────────────────────────┐              │
 └──────────────────────┘   (public IP)  │  │ Public subnet 10.0.0.0/24 (regional)       │   Internet   │
                                         │  │  ┌──────────────────────────────────────┐  │ ◄─ Gateway   │
                                         │  │  │ Compute instance — Oracle Linux 9.8  │  │              │
                                         │  │  │ VM.Standard.E4.Flex  ·  10.0.0.71    │  │   Route table │
                                         │  │  │  ├─ boot volume 47 GB                │  │   Security    │
                                         │  │  │  └─ block volume 50 GB → /data (XFS) │  │   lists       │
                                         │  │  └──────────────────────────────────────┘  │              │
                                         │  └────────────────────────────────────────────┘              │
                                         │                                                              │
                                         │  Object Storage: project08-bucket (Private) → oci-test.txt   │
                                         │  Autonomous AI Database: project08-adb (Lakehouse, 26ai)     │
                                         └──────────────────────────────────────────────────────────────┘
```

---

## Lab 1 — SSH keys
Generated an RSA key pair on Windows. Only the public key is uploaded to OCI; the private key never leaves the laptop.
```powershell
ssh-keygen -t rsa -b 2048 -f $HOME\.ssh\oci_lab_key
Get-Content $HOME\.ssh\oci_lab_key.pub | Set-Clipboard   # paste into the instance form
```
![SSH key generation](screenshots/02-ssh-keygen-windows.png)

## Lab 2 — Virtual Cloud Network
The sandbox provided a pre-built network in my compartment, which I reviewed component by component.

| Component | Value |
|---|---|
| VCN | `LL261140-VCN`, `10.0.0.0/16`, DNS enabled |
| Subnet | `LL261140-SUBNET-PUBLIC`, `10.0.0.0/24`, public, regional |
| Internet gateway | `LL261140-IGW` |
| Route table | `LL261140-ROUTE` (default route to the IGW) |
| Security lists | `LL261140-SECLIST`, `SL 1`, `SL 2` |

![VCN list](screenshots/03-vcn-list.png)
![VCN details](screenshots/04-vcn-details.png)
![Subnets](screenshots/05-subnets.png)
![Internet gateway](screenshots/06-internet-gateway.png)
![Route table](screenshots/08-route-table.png)
![Security lists](screenshots/07-security-lists.png)

**Egress rules:** outbound traffic is limited to *All YYZ Services in Oracle Services Network* (YYZ is the Toronto region code), so the sandbox restricts general internet egress.
![Egress rules](screenshots/09-egress-rules.png)

## Lab 3 — Compute instance
| Setting | Value |
|---|---|
| Image | Oracle Linux 9.8 |
| Shape | `VM.Standard.E4.Flex`, 1 OCPU, 16 GB |
| Placement | AD-1, FD-1 |
| Network | `LL261140-SUBNET-PUBLIC`, public IPv4 assigned |
| Security | In-transit encryption enabled, Instance Metadata Service v2 only |
| SSH | My own public key (paste) |

![Instance running](screenshots/11-instance-running.png)
![Instance access](screenshots/12-instance-access.png)

**Connected from my laptop:**
```powershell
ssh -i $HOME\.ssh\oci_lab_key opc@<public-ip>
```
```bash
hostname                          # instance-20261206-1536
cat /etc/os-release | head -2     # Oracle Linux Server 9.8
ip -br addr                       # ens3 10.0.0.71/24
df -h /                           # 30 GB root, 30% used
```
![SSH connected](screenshots/13-ssh-connected.png)

## Lab 4 — Block volume
Created a 50 GB volume in the **same availability domain** as the instance, attached it as paravirtualized (read/write), then prepared it in Linux:
```bash
lsblk                              # new disk: sdb 50G (sda is the boot disk, untouched)
sudo mkfs.xfs /dev/sdb
sudo mkdir -p /data
sudo mount /dev/sdb /data
df -h /data                        # /dev/sdb 50G mounted on /data
```
> For production I would add it to `/etc/fstab` by UUID with the `_netdev,nofail` options, so the instance still boots if the volume is detached.

![Block volume](screenshots/14-block-volume-created.png)
![Volume attached](screenshots/15-volume-attached.png)
![Volume mounted](screenshots/16-volume-mounted.png)

## Lab 5 — Object Storage
Created `project08-bucket` (Standard tier, Oracle-managed encryption, **Private** visibility) and uploaded a test object.
![Bucket object](screenshots/17-bucket-object.png)
![Bucket private](screenshots/18-bucket-private.png)

## Lab 6 — Autonomous AI Database
| Setting | Value |
|---|---|
| Display / DB name | `project08-adb` / `PROJ08ADB` |
| Workload | Lakehouse |
| Deployment | Serverless |
| Version | 26ai |
| Network access | Secure access from everywhere |
| DR | Backup-based local disaster recovery (Primary) |

![ADB available](screenshots/19-adb-available.png)

## OCI CLI (Cloud Shell)
Verified the storage resources from the command line instead of the console:
```bash
oci os bucket list --compartment-id <compartment-ocid> --query "data[].name"
# [ "project08-bucket" ]
oci os object list --bucket-name project08-bucket --query "data[].name"
# [ "oci-test.txt" ]
```
![OCI CLI](screenshots/20-oci-cli-cloud-shell.png)

---

## Troubleshooting
Real issues from this build, and how I resolved them.

| # | Issue | Diagnosis | Resolution |
|---|---|---|---|
| 1 | Code Editor: *"Policy missing: not authorized"* | The sandbox user had no IAM policy for Code Editor | Generated SSH keys locally on Windows. Cloud Shell itself worked and was later used for the OCI CLI |
| 2 | VCN wizard: *"Authorization failed or requested resource not found"* | The list view was filtered on the **root** compartment, and the sandbox only allows the assigned compartment, where a VCN already existed | Switched the filter to `LL261140-COMPARTMENT` and used the pre-provisioned VCN |
| 3 | Instance create: *"compartment quotas were exceeded: standard-e5-core-count"* | The default shape (E5) has a zero quota in this compartment | Changed the shape to `VM.Standard.E4.Flex` (1 OCPU), and the instance launched |
| 4 | ADB create: quota exceeded for `atp-ecpu-count`, then `adb-developer-count` | Transaction Processing and the Developer tier were not allowed by the compartment quota | Read the quota names and switched to the **Lakehouse** workload, which was within quota |

![E5 quota error](screenshots/10-e5-quota-error.png)

**Lesson:** OCI quota errors name the exact quota (for example `standard-e5-core-count`). Reading that name tells you which shape or workload to change, instead of guessing.

## Security notes
- SSH key authentication only. The private key stays on the laptop and isn't in this repository
- The bucket is private by default, and the instance uses Instance Metadata Service v2 only
- No credentials or passwords are stored in this repository
- The sandbox and all its resources were deleted automatically when the reservation ended

## Key learnings
- **Compartments and quotas** control what you can create, so always check the compartment filter first
- A VCN alone isn't enough: subnet, gateway, route table and security lists all have to line up for connectivity
- Block volumes must be in the **same availability domain** as the instance
- How the same task looks in the **console** and in the **OCI CLI**
- Reading the exact error text turns a blocked step into a quick fix

## Related
- Certifications: Oracle Cloud Infrastructure Foundations Associate, Oracle Cloud Infrastructure Architect Associate
- Design project: [Cloud migration plan on OCI (Riyadh + Jeddah)](../06-cloud-migration-plan)

---
**Author:** Mohammed Junaid · [LinkedIn](https://www.linkedin.com/in/mohammed-junaid-221b7323b) · [GitHub](https://github.com/MohammedJunaidspec)
