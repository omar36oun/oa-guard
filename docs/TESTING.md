# Testing

## Automated

```powershell
powershell -STA -NoProfile -ExecutionPolicy RemoteSigned -File .\tests\Invoke-Tests.ps1
```

52 checks, one PASS or FAIL line each; the exit code is non-zero on any failure. The same suite runs on GitHub Actions.

| Area | What is checked | How |
|---|---|---|
| Syntax | Every `.ps1` file parses | PowerShell parser |
| Catalog | Unique ids, required fields, undo note and admin reason where needed, confirmation rule, no `wmic`, quick fix does not reset the network | Data checks |
| Execution | Output captured, exit codes, error stream, PowerShell steps and quoting, a failing step does not hide the next, 20,000 lines on both streams without deadlock, input-waiting command, Stop, a program that cannot start | **Real but harmless processes** (`echo`, `exit`, `ping 127.0.0.1`) |
| Logging and report | Start and end lines, location under the user data folder, report text and file, an unwritable log never breaks the program | Real files in a temporary folder |
| Window | Builds, navigation, cards, read-only runs without confirmation, declining runs nothing, accepting runs it, multi-step order, busy refusal, Stop button, start failure, administrator blocking and the restart offer, technician mode, report button | The real window, created but never shown, with **fake processes** and replaced dialogs |

**Not tested automatically:** the real maintenance commands (`sfc`, `DISM`, `netsh`, `chkdsk`, `winget` and so on), the UAC prompt and the elevated restart, the visual appearance, and any Windows version other than the one the tests ran on. No test touches your network settings, drives or installed software.

## Done by hand on 2026-12-06

- Opened the window through `Start-OAGuard.cmd` on Windows 10 (22H2) as a normal user: the window opened, showed "STANDARD USER", and the log file was written to `%LOCALAPPDATA%\OAGuard\logs`.
- Ran **only** "Test connectivity (ping)" for real from the window. Its output, exit code and success message appeared; the screenshot in the README is from that run.
- Opened the confirmation dialog for "Reset TCP/IP stack" and cancelled it (screenshot in `docs/img`). **No system-changing command was run for real.**

## To verify on a real or virtual machine

Use a snapshot or a spare machine for these; they change the system.

1. Click a command that needs administrator rights while not elevated; confirm nothing runs, the explanation appears, and "Yes" starts an elevated copy after the UAC prompt (and "No" or cancelling UAC leaves the standard window open).
2. In the elevated copy, run each read-only command (SFC verify, DISM CheckHealth and ScanHealth, ipconfig, disk usage, battery report) and check the output and exit code.
3. Run each confirmed command once and check that the confirmation text matches what happens: flush DNS, release and renew, Clear TEMP, winget sources, winget upgrade, CHKDSK schedule (then skip the check at start-up), TRIM, group policy refresh.
4. Run Winsock and TCP/IP reset only on a disposable machine; restart afterwards.
5. Press Stop during `sfc /verifyonly` and during a ping; confirm the process disappears from Task Manager.
6. Run on Windows 11 and on a non-English Windows installation.
7. Close the window while a command is running.
