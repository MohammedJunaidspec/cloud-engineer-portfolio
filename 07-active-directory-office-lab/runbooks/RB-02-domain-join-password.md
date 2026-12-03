# RB-02 — Domain join fails: "The user name or password is incorrect"

## Symptom
On PC01, `sysdm.cpl` → Change → Domain `alnoor.local` → the credentials prompt returns:
> The following error occurred attempting to join the domain "alnoor.local": The user name or password is incorrect.

## What it tells us
The error is about **credentials**, not the network. If DNS or connectivity were the problem, the message would be *"An Active Directory Domain Controller for the domain could not be contacted."* So PC01 **can** find the domain.

## Checks
1. Is the account a **domain** account with rights to join computers? Use `ALNOOR\Administrator`, not a local PC account (my first attempt used a local name).
2. Is the password right? Check Caps Lock and special characters (`@`, `!`).

## Fix
Set a known password for the domain administrator on DC01:
```powershell
net user Administrator <new-password>
```
Then retry the join with `ALNOOR\Administrator`.

## Verify
On PC01:
```powershell
hostname                                         # PC01
(Get-CimInstance Win32_ComputerSystem).Domain    # alnoor.local
```
On DC01:
```powershell
Get-ADComputer PC01
```

## Prevention
Keep lab credentials in a private password note. Never store them in the repository.
