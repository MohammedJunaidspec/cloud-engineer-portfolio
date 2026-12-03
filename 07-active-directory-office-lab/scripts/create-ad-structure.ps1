# =============================================================
# create-ad-structure.ps1 - OUs, groups and users for Al-Noor Trading
# Project 07 - Small Office IT Setup with Active Directory
# Author: Mohammed Junaid
# Run on DC01 in an elevated PowerShell session.
# The initial password is asked for at runtime and is NOT stored in this file.
# =============================================================

Import-Module ActiveDirectory

$domain = "DC=alnoor,DC=local"
$root   = "OU=AlNoor,$domain"

# --- OUs ---
if (-not (Get-ADOrganizationalUnit -Filter "Name -eq 'AlNoor'" -ErrorAction SilentlyContinue)) {
    New-ADOrganizationalUnit -Name "AlNoor" -Path $domain
}
foreach ($ou in "HR","Finance","IT","Computers") {
    if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$ou'" -SearchBase $root -ErrorAction SilentlyContinue)) {
        New-ADOrganizationalUnit -Name $ou -Path $root
    }
}

# --- Security groups (one per department) ---
foreach ($dept in "HR","Finance","IT") {
    if (-not (Get-ADGroup -Filter "Name -eq 'GG_$dept'" -ErrorAction SilentlyContinue)) {
        New-ADGroup -Name "GG_$dept" -GroupScope Global -GroupCategory Security -Path "OU=$dept,$root"
    }
}

# --- Users ---
$pw = Read-Host "Initial password for new users" -AsSecureString

$users = @(
    @{First="Sara";   Last="Ali";    Dept="HR"},
    @{First="Omar";   Last="Khan";   Dept="HR"},
    @{First="Fatima"; Last="Noor";   Dept="Finance"},
    @{First="Yousef"; Last="Saleh";  Dept="Finance"},
    @{First="Ahmed";  Last="Hassan"; Dept="IT"},
    @{First="Junaid"; Last="Admin";  Dept="IT"}
)

foreach ($u in $users) {
    $sam = ("{0}.{1}" -f $u.First, $u.Last).ToLower()
    if (-not (Get-ADUser -Filter "SamAccountName -eq '$sam'" -ErrorAction SilentlyContinue)) {
        New-ADUser -Name "$($u.First) $($u.Last)" `
                   -GivenName $u.First -Surname $u.Last `
                   -SamAccountName $sam -UserPrincipalName "$sam@alnoor.local" `
                   -Department $u.Dept -Path "OU=$($u.Dept),$root" `
                   -AccountPassword $pw -Enabled $true -ChangePasswordAtLogon $true
    }
    Add-ADGroupMember -Identity "GG_$($u.Dept)" -Members $sam
    Write-Host "OK  $sam -> GG_$($u.Dept)"
}

# --- Verify ---
"GG_HR","GG_Finance","GG_IT" | ForEach-Object {
    Write-Host "`n$_"
    Get-ADGroupMember $_ | Select-Object -ExpandProperty Name
}
