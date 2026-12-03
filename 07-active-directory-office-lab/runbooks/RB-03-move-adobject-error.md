# RB-03 — Move-ADObject: "the object's parent is either uninstantiated or deleted"

## Symptom
```powershell
Get-ADComputer PC01 | Move-ADObject -TargetPath "OU=Computer,OU=AlNoor,DC=alnoor,DC=local"
```
returned:
> Move-ADObject : The operation could not be performed because the object's parent is either uninstantiated or deleted

I also couldn't find PC01 in either "Computers" folder in AD Users and Computers.

## Diagnosis
1. The error text showed the object's real location: `CN=PC01,OU=AlNoor,DC=alnoor,DC=local`. PC01 was directly in the **AlNoor** OU, not in a Computers folder.
2. "Parent … uninstantiated" means the **target OU in `-TargetPath` doesn't exist**.
3. The OU is named **`Computers`**, but the command said **`Computer`**.

A quick way to list where every computer is:
```powershell
Get-ADComputer -Filter * | Format-Table Name, DistinguishedName
```

## Fix
```powershell
Get-ADComputer PC01 | Move-ADObject -TargetPath "OU=Computers,OU=AlNoor,DC=alnoor,DC=local"
```
No output = success. Then refresh (F5) in AD Users and Computers.

## Why it matters
The **Block-USB-Storage** GPO is linked to `AlNoor/Computers`. A computer outside that OU doesn't get the policy.

## Prevention
Copy OU paths from `Get-ADOrganizationalUnit -Filter * | Select DistinguishedName` instead of typing them. Use **Tab** to complete cmdlet names.
