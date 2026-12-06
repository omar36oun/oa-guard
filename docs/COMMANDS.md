# Command reference

Generated from `src/OAGuard.Catalog.ps1` by `tools/Export-CommandTable.ps1`. Do not edit by hand.

**Effect:** *Read-only* commands run without a confirmation. *Creates a report file* writes one new file and says where. *Changes system settings or software* and *Deletes files* always show a confirmation first.

## Quick Repair

A small set of low-risk steps for a slow or misbehaving PC.

| Command | What it runs | Effect | Admin | Restart | Internet | Confirmation | Undo |
|---|---|---|---|---|---|---|---|
| Quick Fix (safe set) | `ipconfig /flushdns`<br>`del /q /f /s "%TEMP%\*"`<br>`sfc /verifyonly` | Deletes files | yes | no | no | yes | Deleted temporary files cannot be restored. The DNS cache refills by itself. The system file scan only reports. |

## System Repair

Check and repair Windows system files with Microsoft tools.

| Command | What it runs | Effect | Admin | Restart | Internet | Confirmation | Undo |
|---|---|---|---|---|---|---|---|
| SFC - verify only | `sfc /verifyonly` | Read-only | yes | no | no | no | - |
| SFC - scan and repair | `sfc /scannow` | Changes system settings or software | yes | no | no | yes | Not reversible, but only Windows-supplied versions of system files are restored. |
| DISM - CheckHealth | `DISM /Online /Cleanup-Image /CheckHealth` | Read-only | yes | no | no | no | - |
| DISM - ScanHealth | `DISM /Online /Cleanup-Image /ScanHealth` | Read-only | yes | no | no | no | - |
| DISM - RestoreHealth | `DISM /Online /Cleanup-Image /RestoreHealth` | Changes system settings or software | yes | no | yes | yes | Not reversible; it replaces damaged component files with Microsoft-supplied ones. |

## Cleanup

Delete temporary files. Deleted files cannot be restored, so each of these asks first.

| Command | What it runs | Effect | Admin | Restart | Internet | Confirmation | Undo |
|---|---|---|---|---|---|---|---|
| Clear user TEMP | `del /q /f /s "%TEMP%\*"` | Deletes files | no | no | no | yes | Deleted files cannot be restored. Close your programs first. |
| Clear Windows TEMP | `del /q /f /s "%SystemRoot%\Temp\*"` | Deletes files | yes | no | no | yes | Deleted files cannot be restored. |
| Disk Cleanup (opens the tool) | `cleanmgr.exe` | Read-only | no | no | no | no | - |
| Clear Prefetch | `del /q /f /s "%SystemRoot%\Prefetch\*"` | Deletes files | yes | no | no | yes | Windows recreates the files automatically. |

## Network Fix

Diagnose and repair network problems. The resets change network settings and are listed last.

| Command | What it runs | Effect | Admin | Restart | Internet | Confirmation | Undo |
|---|---|---|---|---|---|---|---|
| Show IP information | `ipconfig /all` | Read-only | no | no | no | no | - |
| Test connectivity (ping) | `ping -n 4 8.8.8.8` | Read-only | no | no | yes | no | - |
| Flush DNS cache | `ipconfig /flushdns` | Changes system settings or software | yes | no | no | yes | The cache refills by itself. |
| Release and renew IP | `ipconfig /release`<br>`ipconfig /renew` | Changes system settings or software | yes | no | no | yes | The network adapter normally receives an address again at once. |
| Reset Winsock | `netsh winsock reset` | Changes system settings or software | yes | yes | no | yes | Not reversible. Reinstall or repair network software that stops working. |
| Reset TCP/IP stack | `netsh int ip reset` | Changes system settings or software | yes | yes | no | yes | Not reversible. Re-enter any manual IP address, gateway or DNS settings afterwards. |

## Disk & Storage

Check disk space and the health of the system drive.

| Command | What it runs | Effect | Admin | Restart | Internet | Confirmation | Undo |
|---|---|---|---|---|---|---|---|
| Show disk usage | `Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" \| Select-Object DeviceID, @{n='SizeGB';e={[math]::Round($_.Size/1GB,1)}}, @{n='FreeGB';e={[math]::Round($_.FreeSpace/1GB,1)}} \| Format-Table -AutoSize \| Out-String -Width 120` | Read-only | no | no | no | no | - |
| CHKDSK - schedule at restart | `echo Y\| chkdsk %SystemDrive% /f /r` | Changes system settings or software | yes | yes | no | yes | The check runs at the next start-up; Windows lets you skip it by pressing a key during its countdown. |
| Optimize drive (SSD re-trim) | `defrag %SystemDrive% /L /U /V` | Changes system settings or software | yes | no | no | yes | Nothing to undo; it only tells the SSD which blocks are free. |

## Updates

Update installed software with winget and ask Windows Update to run.

| Command | What it runs | Effect | Admin | Restart | Internet | Confirmation | Undo |
|---|---|---|---|---|---|---|---|
| Update winget sources | `winget source update` | Changes system settings or software | no | no | yes | yes | Only refreshes a list; nothing to undo. |
| Upgrade all apps (winget) | `winget upgrade --all --silent --accept-source-agreements --accept-package-agreements` | Changes system settings or software | no | no | yes | yes | Updates are not rolled back by this tool. Some programs may close or restart. |
| Ask Windows Update to run | `usoclient StartScan`<br>`usoclient StartDownload`<br>`usoclient StartInstall` | Changes system settings or software | yes | no | yes | yes | Installed updates can be removed in Windows Settings > Windows Update > Update history. |

## System Info

Reports and the standard Windows diagnostic tools.

| Command | What it runs | Effect | Admin | Restart | Internet | Confirmation | Undo |
|---|---|---|---|---|---|---|---|
| System Information | `msinfo32.exe` | Read-only | no | no | no | no | - |
| Event Viewer | `eventvwr.msc` | Read-only | no | no | no | no | - |
| Resource Monitor | `resmon.exe` | Read-only | no | no | no | no | - |
| Battery report | `$p = Join-Path ([Environment]::GetFolderPath('Desktop')) 'battery_report.html'; powercfg /batteryreport /output $p; "Report file: $p"` | Creates a report file | no | no | no | no | - |
| Power efficiency report | `$p = Join-Path ([Environment]::GetFolderPath('Desktop')) 'energy_report.html'; powercfg /energy /output $p; "Report file: $p"` | Creates a report file | yes | no | no | no | - |
| Refresh group policy | `gpupdate /force` | Changes system settings or software | yes | no | no | yes | Policy follows the settings of your administrator; there is nothing to undo here. |
