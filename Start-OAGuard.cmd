@echo off
rem Starts OA Guard as a normal user. Nothing here changes any file, policy or setting.
rem RemoteSigned applies to this one PowerShell process only. A policy set by an administrator still wins.
rem If Windows refuses to run the script because it was downloaded, right-click OAGuard.ps1 and the other
rem .ps1 files, choose Properties, tick "Unblock" (or run Unblock-File), then start again.
cd /d "%~dp0"
start "" powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -WindowStyle Hidden -File "%~dp0OAGuard.ps1"
