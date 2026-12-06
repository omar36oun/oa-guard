# OA Guard - command catalog.
# Pure data: nothing in this file runs a command. Every entry states what it does, whether it needs
# administrator rights, whether it needs a restart, and how (or whether) it can be undone.
#
# Impact:
#   ReadOnly  reads or displays information, or opens a Windows tool. Runs without a confirmation.
#   Creates   writes a new report file. Runs without a confirmation; the output names the file.
#   Changes   changes Windows settings, caches or installed software. Always asks first.
#   Deletes   deletes files. Always asks first.
# Kind of step:
#   Cmd       a command line run with cmd.exe
#   Ps        PowerShell code run in a separate powershell.exe (-EncodedCommand)
#   Launch    opens a Windows program and does not wait for it

function New-OAGuardStep {
    param(
        [Parameter(Mandatory)][string]$Label,
        [Parameter(Mandatory)][ValidateSet('Cmd', 'Ps', 'Launch')][string]$Kind,
        [Parameter(Mandatory)][string]$Text
    )
    @{ Label = $Label; Kind = $Kind; Text = $Text }
}

function New-OAGuardCommand {
    param(
        [Parameter(Mandatory)][string]$Id,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$Desc,
        [Parameter(Mandatory)][string]$When,
        [Parameter(Mandatory)][ValidateSet('ReadOnly', 'Creates', 'Changes', 'Deletes')][string]$Impact,
        [Parameter(Mandatory)][object[]]$Steps,
        [bool]$Admin = $false,
        [string]$AdminReason = '',
        [bool]$Restart = $false,
        [bool]$Internet = $false,
        [bool]$Long = $false,
        [string]$Undo = ''
    )
    @{
        Id = $Id; Name = $Name; Desc = $Desc; When = $When; Impact = $Impact; Steps = $Steps
        Admin = $Admin; AdminReason = $AdminReason; Restart = $Restart; Internet = $Internet; Long = $Long; Undo = $Undo
    }
}

function Get-OAGuardCatalog {
    $adminFiles = 'This command reads or repairs protected Windows system files, which needs administrator rights.'
    $adminNet = 'Changing network settings needs administrator rights.'

    @(
        @{
            Name = 'Quick Repair'; Color = '#00d4ff'
            Info = 'A small set of low-risk steps for a slow or misbehaving PC.'
            Commands = @(
                (New-OAGuardCommand -Id 'quick-safe' -Name 'Quick Fix (safe set)' `
                    -Desc 'Flushes the DNS cache, deletes your temporary files and runs a read-only system file scan. It does not reset any network settings.' `
                    -When 'When the PC feels slow or a website will not load, and you want the least risky first step.' `
                    -Impact Deletes -Admin $true -AdminReason $adminFiles -Long $true `
                    -Undo 'Deleted temporary files cannot be restored. The DNS cache refills by itself. The system file scan only reports.' `
                    -Steps @(
                        (New-OAGuardStep 'Flush the DNS cache' Cmd 'ipconfig /flushdns'),
                        (New-OAGuardStep 'Delete your temporary files' Cmd 'del /q /f /s "%TEMP%\*"'),
                        (New-OAGuardStep 'Scan system files (read-only)' Cmd 'sfc /verifyonly')
                    ))
            )
        },
        @{
            Name = 'System Repair'; Color = '#378add'
            Info = 'Check and repair Windows system files with Microsoft tools.'
            Commands = @(
                (New-OAGuardCommand -Id 'sfc-verify' -Name 'SFC - verify only' `
                    -Desc 'Scans protected system files and reports problems without repairing anything.' `
                    -When 'First step when Windows shows odd errors or apps crash.' `
                    -Impact ReadOnly -Admin $true -AdminReason $adminFiles -Long $true `
                    -Steps @(, (New-OAGuardStep 'System File Checker (verify only)' Cmd 'sfc /verifyonly'))),
                (New-OAGuardCommand -Id 'sfc-scan' -Name 'SFC - scan and repair' `
                    -Desc 'Scans protected system files and replaces damaged ones with the Windows copies.' `
                    -When 'After the verify-only scan reports integrity violations.' `
                    -Impact Changes -Admin $true -AdminReason $adminFiles -Long $true `
                    -Undo 'Not reversible, but only Windows-supplied versions of system files are restored.' `
                    -Steps @(, (New-OAGuardStep 'System File Checker' Cmd 'sfc /scannow'))),
                (New-OAGuardCommand -Id 'dism-check' -Name 'DISM - CheckHealth' `
                    -Desc 'Quick check whether the Windows image has been flagged as damaged.' `
                    -When 'Starting point before ScanHealth.' `
                    -Impact ReadOnly -Admin $true -AdminReason $adminFiles `
                    -Steps @(, (New-OAGuardStep 'DISM CheckHealth' Cmd 'DISM /Online /Cleanup-Image /CheckHealth'))),
                (New-OAGuardCommand -Id 'dism-scan' -Name 'DISM - ScanHealth' `
                    -Desc 'Deeper scan of the Windows image for corruption. Reports only.' `
                    -When 'When CheckHealth is unclear or SFC cannot repair files.' `
                    -Impact ReadOnly -Admin $true -AdminReason $adminFiles -Long $true `
                    -Steps @(, (New-OAGuardStep 'DISM ScanHealth' Cmd 'DISM /Online /Cleanup-Image /ScanHealth'))),
                (New-OAGuardCommand -Id 'dism-restore' -Name 'DISM - RestoreHealth' `
                    -Desc 'Repairs the Windows image, downloading replacement files from Windows Update when needed.' `
                    -When 'After ScanHealth confirms corruption. Needs an internet connection.' `
                    -Impact Changes -Admin $true -AdminReason $adminFiles -Internet $true -Long $true `
                    -Undo 'Not reversible; it replaces damaged component files with Microsoft-supplied ones.' `
                    -Steps @(, (New-OAGuardStep 'DISM RestoreHealth' Cmd 'DISM /Online /Cleanup-Image /RestoreHealth')))
            )
        },
        @{
            Name = 'Cleanup'; Color = '#00ff9c'
            Info = 'Delete temporary files. Deleted files cannot be restored, so each of these asks first.'
            Commands = @(
                (New-OAGuardCommand -Id 'temp-user' -Name 'Clear user TEMP' `
                    -Desc 'Deletes the files in your own temporary folder. Files that are in use are skipped.' `
                    -When 'To free space or after closing programs that left temporary files behind.' `
                    -Impact Deletes -Undo 'Deleted files cannot be restored. Close your programs first.' `
                    -Steps @(, (New-OAGuardStep 'Delete files in your TEMP folder' Cmd 'del /q /f /s "%TEMP%\*"'))),
                (New-OAGuardCommand -Id 'temp-windows' -Name 'Clear Windows TEMP' `
                    -Desc 'Deletes the files in the system-wide temporary folder. Files that are in use are skipped.' `
                    -When 'Together with Clear user TEMP when disk space is low.' `
                    -Impact Deletes -Admin $true -AdminReason 'The Windows temporary folder is protected.' `
                    -Undo 'Deleted files cannot be restored.' `
                    -Steps @(, (New-OAGuardStep 'Delete files in the Windows TEMP folder' Cmd 'del /q /f /s "%SystemRoot%\Temp\*"'))),
                (New-OAGuardCommand -Id 'disk-cleanup' -Name 'Disk Cleanup (opens the tool)' `
                    -Desc 'Opens the standard Windows Disk Cleanup program. Nothing is deleted until you choose items there.' `
                    -When 'Occasional cleanup where you want to choose the categories yourself.' `
                    -Impact ReadOnly `
                    -Steps @(, (New-OAGuardStep 'Open Disk Cleanup' Launch 'cleanmgr.exe'))),
                (New-OAGuardCommand -Id 'prefetch' -Name 'Clear Prefetch' `
                    -Desc 'Deletes Prefetch files. Windows rebuilds them, and apps can start slightly slower until it has. Rarely needed.' `
                    -When 'Only when troubleshooting a specific application start-up problem.' `
                    -Impact Deletes -Admin $true -AdminReason 'The Prefetch folder is protected.' `
                    -Undo 'Windows recreates the files automatically.' `
                    -Steps @(, (New-OAGuardStep 'Delete files in the Prefetch folder' Cmd 'del /q /f /s "%SystemRoot%\Prefetch\*"')))
            )
        },
        @{
            Name = 'Network Fix'; Color = '#22d3ee'
            Info = 'Diagnose and repair network problems. The resets change network settings and are listed last.'
            Commands = @(
                (New-OAGuardCommand -Id 'net-info' -Name 'Show IP information' `
                    -Desc 'Shows the settings of every network adapter. The output includes your addresses, so do not paste it publicly.' `
                    -When 'When you need the IP address, DNS servers, gateway or MAC address.' `
                    -Impact ReadOnly `
                    -Steps @(, (New-OAGuardStep 'ipconfig /all' Cmd 'ipconfig /all'))),
                (New-OAGuardCommand -Id 'net-ping' -Name 'Test connectivity (ping)' `
                    -Desc 'Sends four pings to 8.8.8.8 (Google Public DNS) to check that the internet is reachable.' `
                    -When 'When you doubt that the connection works. Fast and harmless.' `
                    -Impact ReadOnly -Internet $true `
                    -Steps @(, (New-OAGuardStep 'ping 8.8.8.8' Cmd 'ping -n 4 8.8.8.8'))),
                (New-OAGuardCommand -Id 'net-flush' -Name 'Flush DNS cache' `
                    -Desc 'Clears the local DNS cache.' `
                    -When 'When a website will not load, or after changing DNS servers.' `
                    -Impact Changes -Admin $true -AdminReason $adminNet -Undo 'The cache refills by itself.' `
                    -Steps @(, (New-OAGuardStep 'Flush the DNS cache' Cmd 'ipconfig /flushdns'))),
                (New-OAGuardCommand -Id 'net-renew' -Name 'Release and renew IP' `
                    -Desc 'Gives up the current IP address and requests a new one. The connection drops for a moment; a remote session may disconnect.' `
                    -When 'When the PC has no local network connection or the wrong address.' `
                    -Impact Changes -Admin $true -AdminReason $adminNet -Undo 'The network adapter normally receives an address again at once.' `
                    -Steps @(
                        (New-OAGuardStep 'Release the IP address' Cmd 'ipconfig /release'),
                        (New-OAGuardStep 'Request a new IP address' Cmd 'ipconfig /renew')
                    )),
                (New-OAGuardCommand -Id 'net-winsock' -Name 'Reset Winsock' `
                    -Desc 'Resets the Winsock catalog to its defaults. Software that registered its own network providers, such as some VPN or security products, may need repair.' `
                    -When 'When apps cannot connect although other devices have internet. Needs a restart.' `
                    -Impact Changes -Admin $true -AdminReason $adminNet -Restart $true `
                    -Undo 'Not reversible. Reinstall or repair network software that stops working.' `
                    -Steps @(, (New-OAGuardStep 'netsh winsock reset' Cmd 'netsh winsock reset'))),
                (New-OAGuardCommand -Id 'net-ipreset' -Name 'Reset TCP/IP stack' `
                    -Desc 'Resets the TCP/IP configuration to defaults. This can remove manually configured IP settings, so write them down first.' `
                    -When 'A last resort after the other network steps. Needs a restart.' `
                    -Impact Changes -Admin $true -AdminReason $adminNet -Restart $true `
                    -Undo 'Not reversible. Re-enter any manual IP address, gateway or DNS settings afterwards.' `
                    -Steps @(, (New-OAGuardStep 'netsh int ip reset' Cmd 'netsh int ip reset')))
            )
        },
        @{
            Name = 'Disk & Storage'; Color = '#f59e0b'
            Info = 'Check disk space and the health of the system drive.'
            Commands = @(
                (New-OAGuardCommand -Id 'disk-usage' -Name 'Show disk usage' `
                    -Desc 'Lists total and free space for each local drive.' `
                    -When 'When you need to know how much space is left.' `
                    -Impact ReadOnly `
                    -Steps @(, (New-OAGuardStep 'Read drive sizes' Ps 'Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" | Select-Object DeviceID, @{n=''SizeGB'';e={[math]::Round($_.Size/1GB,1)}}, @{n=''FreeGB'';e={[math]::Round($_.FreeSpace/1GB,1)}} | Format-Table -AutoSize | Out-String -Width 120'))),
                (New-OAGuardCommand -Id 'disk-chkdsk' -Name 'CHKDSK - schedule at restart' `
                    -Desc 'Schedules a full check and repair of the system drive for the next restart. It answers the "schedule this check" prompt with Y for you. The check can take hours.' `
                    -When 'After disk errors, corrupted files or unexplained crashes.' `
                    -Impact Changes -Admin $true -AdminReason 'Disk repair needs administrator rights.' -Restart $true -Long $true `
                    -Undo 'The check runs at the next start-up; Windows lets you skip it by pressing a key during its countdown.' `
                    -Steps @(, (New-OAGuardStep 'Schedule chkdsk for the system drive' Cmd 'echo Y| chkdsk %SystemDrive% /f /r'))),
                (New-OAGuardCommand -Id 'disk-trim' -Name 'Optimize drive (SSD re-trim)' `
                    -Desc 'Sends a re-trim command to the system drive. Intended for SSDs; it is not a defragmentation.' `
                    -When 'Occasional maintenance on a solid-state drive.' `
                    -Impact Changes -Admin $true -AdminReason 'Drive optimization needs administrator rights.' `
                    -Undo 'Nothing to undo; it only tells the SSD which blocks are free.' `
                    -Steps @(, (New-OAGuardStep 'defrag /L on the system drive' Cmd 'defrag %SystemDrive% /L /U /V')))
            )
        },
        @{
            Name = 'Updates'; Color = '#a78bfa'
            Info = 'Update installed software with winget and ask Windows Update to run.'
            Commands = @(
                (New-OAGuardCommand -Id 'winget-source' -Name 'Update winget sources' `
                    -Desc 'Refreshes the list of packages that winget knows about.' `
                    -When 'First, if winget shows outdated results.' `
                    -Impact Changes -Internet $true -Undo 'Only refreshes a list; nothing to undo.' `
                    -Steps @(, (New-OAGuardStep 'winget source update' Cmd 'winget source update'))),
                (New-OAGuardCommand -Id 'winget-all' -Name 'Upgrade all apps (winget)' `
                    -Desc 'Installs available updates for every program that winget manages, without asking again. It accepts the winget source and package agreements for you.' `
                    -When 'Occasionally, to keep software up to date. Close important work first.' `
                    -Impact Changes -Internet $true -Long $true `
                    -Undo 'Updates are not rolled back by this tool. Some programs may close or restart.' `
                    -Steps @(, (New-OAGuardStep 'winget upgrade --all' Cmd 'winget upgrade --all --silent --accept-source-agreements --accept-package-agreements'))),
                (New-OAGuardCommand -Id 'win-update' -Name 'Ask Windows Update to run' `
                    -Desc 'Asks Windows Update to scan, download and install updates using usoclient, a Microsoft component that is not officially documented. It may do nothing on some Windows builds.' `
                    -When 'When you want updates started now instead of waiting.' `
                    -Impact Changes -Admin $true -AdminReason 'Starting Windows Update needs administrator rights.' -Internet $true -Long $true `
                    -Undo 'Installed updates can be removed in Windows Settings > Windows Update > Update history.' `
                    -Steps @(
                        (New-OAGuardStep 'Start a scan' Cmd 'usoclient StartScan'),
                        (New-OAGuardStep 'Start the download' Cmd 'usoclient StartDownload'),
                        (New-OAGuardStep 'Start the install' Cmd 'usoclient StartInstall')
                    ))
            )
        },
        @{
            Name = 'System Info'; Color = '#fb923c'
            Info = 'Reports and the standard Windows diagnostic tools.'
            Commands = @(
                (New-OAGuardCommand -Id 'sys-info' -Name 'System Information' `
                    -Desc 'Opens the Windows System Information tool.' `
                    -When 'To see hardware, memory and Windows version details.' `
                    -Impact ReadOnly `
                    -Steps @(, (New-OAGuardStep 'Open System Information' Launch 'msinfo32.exe'))),
                (New-OAGuardCommand -Id 'event-viewer' -Name 'Event Viewer' `
                    -Desc 'Opens the Windows Event Viewer.' `
                    -When 'When investigating crashes or recurring errors.' `
                    -Impact ReadOnly `
                    -Steps @(, (New-OAGuardStep 'Open Event Viewer' Launch 'eventvwr.msc'))),
                (New-OAGuardCommand -Id 'res-monitor' -Name 'Resource Monitor' `
                    -Desc 'Opens the Windows Resource Monitor (CPU, memory, disk, network).' `
                    -When 'To see which program is using resources.' `
                    -Impact ReadOnly `
                    -Steps @(, (New-OAGuardStep 'Open Resource Monitor' Launch 'resmon.exe'))),
                (New-OAGuardCommand -Id 'battery-report' -Name 'Battery report' `
                    -Desc 'Creates battery_report.html on your Desktop.' `
                    -When 'On a laptop, to compare battery capacity with its original design capacity.' `
                    -Impact Creates `
                    -Steps @(, (New-OAGuardStep 'powercfg /batteryreport' Ps '$p = Join-Path ([Environment]::GetFolderPath(''Desktop'')) ''battery_report.html''; powercfg /batteryreport /output $p; "Report file: $p"'))),
                (New-OAGuardCommand -Id 'energy-report' -Name 'Power efficiency report' `
                    -Desc 'Observes the PC for about a minute, then creates energy_report.html on your Desktop.' `
                    -When 'To find out which devices or settings waste power.' `
                    -Impact Creates -Admin $true -AdminReason 'The energy trace needs administrator rights.' -Long $true `
                    -Steps @(, (New-OAGuardStep 'powercfg /energy' Ps '$p = Join-Path ([Environment]::GetFolderPath(''Desktop'')) ''energy_report.html''; powercfg /energy /output $p; "Report file: $p"'))),
                (New-OAGuardCommand -Id 'gpupdate' -Name 'Refresh group policy' `
                    -Desc 'Re-applies group policy settings now. Windows may ask you to sign out or restart.' `
                    -When 'After a group policy change, or on a domain-joined PC when settings look stale.' `
                    -Impact Changes -Admin $true -AdminReason 'Computer policy can only be refreshed with administrator rights.' `
                    -Undo 'Policy follows the settings of your administrator; there is nothing to undo here.' `
                    -Steps @(, (New-OAGuardStep 'gpupdate /force' Cmd 'gpupdate /force')))
            )
        }
    )
}

# Returns a list of problems found in the catalog (empty when it is consistent). Used by the tests.
function Test-OAGuardCatalog {
    param($Catalog = (Get-OAGuardCatalog))
    $problems = New-Object 'System.Collections.Generic.List[string]'
    $ids = @{}
    foreach ($section in $Catalog) {
        foreach ($key in 'Name', 'Color', 'Info', 'Commands') { if (-not $section.ContainsKey($key) -or -not $section[$key]) { $problems.Add("section '$($section.Name)' is missing $key") } }
        foreach ($c in $section.Commands) {
            if ($ids.ContainsKey($c.Id)) { $problems.Add("duplicate id $($c.Id)") }
            $ids[$c.Id] = 1
            foreach ($key in 'Id', 'Name', 'Desc', 'When', 'Impact') { if (-not $c[$key]) { $problems.Add("$($c.Id): missing $key") } }
            if (@($c.Steps).Count -lt 1) { $problems.Add("$($c.Id): no steps") }
            foreach ($s in @($c.Steps)) { if (-not $s.Text -or -not $s.Label) { $problems.Add("$($c.Id): step without text or label") } }
            if ($c.Impact -in 'Changes', 'Deletes' -and -not $c.Undo) { $problems.Add("$($c.Id): changes the system but has no undo note") }
            if ($c.Admin -and -not $c.AdminReason) { $problems.Add("$($c.Id): needs administrator rights but does not say why") }
        }
    }
    , $problems.ToArray()
}
