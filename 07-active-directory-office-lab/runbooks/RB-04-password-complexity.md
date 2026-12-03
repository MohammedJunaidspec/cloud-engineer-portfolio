# RB-04 — A strong password is rejected

## Symptom
Resetting Sara Ali's password:
```powershell
net user sara.ali Sara@AlNoor2026!
```
returned:
> The password does not meet the password policy requirements. Check the minimum password length, password complexity and password history requirements.

`Sara@AlNoor2026!` is 16 characters long, with upper case, lower case, numbers and symbols, so it looked like it should pass.

## Root cause
The domain policy has **"Password must meet complexity requirements" = Enabled**. Besides the character rules, complexity also blocks passwords that **contain the user's account name or parts of their display name** (longer than 2 characters). `Sara@…` contains **"Sara"** from the display name *Sara Ali*.

## Fix
Use a password that doesn't include the user's name:
```powershell
net user sara.ali <password-without-name>
net user sara.ali /logonpasswordchg:no
```

## Related check
A short password such as `Test@123` (8 characters) was correctly rejected because of the **12-character minimum**. That's the policy working as designed.

![Password rejected](../screenshots/09-password-rejected.jpg)

## Prevention
Tell users the complexity rules, including "don't use your own name", when they first log in.
