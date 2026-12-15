# OA Guard

A small Windows maintenance utility with a graphical interface, written in PowerShell. It puts common repair and cleanup commands (DNS, network resets, system file checks, temporary files, disk checks, software updates) behind labelled buttons, so you do not have to remember and retype them, and it shows you what each one does before it runs.

OA Guard is a personal utility. It is **not** antivirus, endpoint protection or a security product, and it adds no protection to Windows. It runs standard Windows tools (`sfc`, `DISM`, `ipconfig`, `netsh`, `chkdsk`, `winget` and similar) for you.

[![tests](https://github.com/omar36oun/oa-guard/actions/workflows/tests.yml/badge.svg)](https://github.com/omar36oun/oa-guard/actions/workflows/tests.yml)

![OA Guard showing the Network Fix section and the output of a real ping](docs/img/main-window.png)

*A real screenshot of the program after running "Test connectivity (ping)" on my own PC.*

## Why

I built it for my own use. Fixing a Windows machine often means the same handful of commands, typed from memory, some of them in a particular order and some of them risky. I wanted them in one place, described in plain words, with the dangerous ones asking first.

## What it does

- 28 commands in 7 sections: Quick Repair, System Repair, Cleanup, Network Fix, Disk & Storage, Updates, System Info. The full list, with exactly what each one runs, is in [docs/COMMANDS.md](docs/COMMANDS.md).
- **Asks before it changes anything.** Commands that change settings or delete files show a confirmation that lists the steps, whether administrator rights or a restart are needed, and whether and how the change can be undone. Enter and Escape both mean Cancel.
- **Starts as a normal user.** Commands that need administrator rights say why. If you are not elevated, OA Guard offers to restart itself as administrator (Windows asks you to approve it) instead of failing halfway.
- **Shows what happened.** Output and error output appear in the window as they arrive, with each step's exit code, a clear success or "finished with problems" result, and a Stop button.
- **Keeps a log and a session report** under `%LOCALAPPDATA%\OAGuard\`.
- Technician mode shows the raw command behind each step.

| Command type | Examples | Behaviour |
|---|---|---|
| Read-only | `ipconfig /all`, ping, `sfc /verifyonly`, `DISM /CheckHealth` | Runs when you click |
| Opens a Windows tool | Event Viewer, Resource Monitor, Disk Cleanup | Opens the tool; nothing is deleted until you act there |
| Creates a report | Battery report, power efficiency report | Writes one HTML file to your Desktop and says so |
| Changes the system | Flush DNS, network resets, `sfc /scannow`, `chkdsk`, `winget upgrade --all` | Confirmation first |
| Deletes files | Clear TEMP, Prefetch | Confirmation first |

## Technical highlights

- **Commands are data.** Every command is an entry in one catalog with its steps, effect, administrator and restart needs and undo note. The window, the confirmation dialog and [docs/COMMANDS.md](docs/COMMANDS.md) are all generated from it, and a test fails if an entry is incomplete.
- **No UI in the core.** Running commands, logging and reports live in a module that can be loaded and tested without a window.
- **Output that cannot deadlock.** Each step is its own process; output and error streams are read asynchronously and polled by a timer, and standard input is closed so a command that asks a question cannot hang.
- **Tested without touching the system.** The suite drives the real window with fake processes and replaced dialogs, and runs real but harmless processes for the process layer.

## Requirements

- Windows 10 or 11 with Windows PowerShell 5.1 (included with Windows)
- Administrator rights only for the commands that need them
- `winget` for the two winget commands (included with current Windows 10 and 11)
- Nothing is installed, and no registry or system settings are changed by OA Guard itself

## Run it

1. Download or clone the repository.
2. If you downloaded a ZIP, unblock the files (right-click each `.ps1` > Properties > Unblock, or run `Get-ChildItem -Recurse *.ps1 | Unblock-File`).
3. Double-click `Start-OAGuard.cmd`, or run:

```powershell
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\OAGuard.ps1
```

`RemoteSigned` applies to that one PowerShell process only; it does not change your system's execution policy, and a policy set by an administrator still takes precedence. Read the scripts before you run them: they are short, and the commands are all listed in [docs/COMMANDS.md](docs/COMMANDS.md).

## What it stores and what it sends

- **Stored:** a log of what was started, confirmed, cancelled and finished (`%LOCALAPPDATA%\OAGuard\logs`) and reports you create with the Report button (`...\reports`). The log contains command names and results, not the output.
- **Sent:** nothing. OA Guard has no telemetry and no update check. Only the commands you choose to run use the network: the ping test contacts 8.8.8.8, and `winget`, `DISM /RestoreHealth` and the Windows Update command contact Microsoft or the package sources.

## Safety and limitations

Details are in [docs/SAFETY.md](docs/SAFETY.md). In short:

- The system-changing commands are real. Several cannot be undone (network resets, `sfc /scannow`, deleted files). Read the confirmation.
- The TCP/IP reset can remove manually configured IP settings.
- The Windows Update command uses `usoclient`, which Microsoft does not document; it may do nothing on some Windows builds.
- The program is not code-signed.
- The automated tests do not run the real maintenance commands (see below), so how each one behaves on your Windows version is only as reliable as Windows itself.
- It was written for English-language Windows with a standard layout. Output from the tools appears in the language your Windows uses.

## Testing

```powershell
powershell -STA -NoProfile -ExecutionPolicy RemoteSigned -File .\tests\Invoke-Tests.ps1
```

The suite has 52 checks: the syntax of every script, consistency of the command catalog, running harmless real processes (output capture, exit codes, error output, large output on both streams, input-waiting commands, Stop), logging and reports, and the window itself (created but never shown, with fake processes): confirmations, declining, administrator handling, busy handling, Stop, start failures and the report button.

**What the tests do not do:** run any real maintenance command, test the UAC elevation prompt, or run on every Windows version. [docs/TESTING.md](docs/TESTING.md) lists the checks that need a person on a real or virtual machine, and states what I have and have not checked myself.

## Documentation

- [Command reference](docs/COMMANDS.md)
- [Safety model](docs/SAFETY.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Testing](docs/TESTING.md)
- [Changelog](CHANGELOG.md)

## History

OA Guard started as a basic list of maintenance commands and went through several rewrites (the last original version was 4.0). Version 4.1 is a cleanup for publication: a review of 4.0 found that command output was never shown because of a variable-scope bug, that one click could run network resets and delete files without asking, and that the README promised features the script did not have. Those are fixed and listed in the [changelog](CHANGELOG.md). The original 4.0 script is the first commit of this repository.

## How it was built

This is my project: I started it, decided what it should do and used the original versions on my own computers. I used Claude Code as an AI-assisted development tool for implementation, code generation, debugging, tests and documentation, including the 4.1 rewrite. I am responsible for the project, but I did not write every line of it myself.

## Third-party material

OA Guard contains no third-party code, fonts or images. It runs tools that ship with Windows (and `winget` where you have it), which are not part of this repository.

## Reporting problems

Open an issue at <https://github.com/omar36oun/oa-guard/issues>. Please do not paste the output of `ipconfig /all` or your log files without removing addresses and computer names first.

## License

This repository has no license. You can read it here, but no permission is granted to use, modify or redistribute the code beyond what GitHub's terms allow.
