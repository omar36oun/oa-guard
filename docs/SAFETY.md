# Safety model

OA Guard runs Windows administration commands, so what it does and does not do needs to be explicit.

## What it will never do

- Run anything when it starts. Every command waits for a click.
- Run a command that is not in the catalog. There is no free-text field, no command line input and no file input, so there is nothing to inject into. Every command line is a constant in `src/OAGuard.Catalog.ps1`.
- Download or run code from the internet. (Commands you choose, such as `winget` and `DISM /RestoreHealth`, contact Microsoft and the package sources themselves.)
- Collect or send data, check for updates, or run in the background after you close it.
- Change PowerShell's or Windows' security settings: no execution-policy change, no disabling of Defender, firewall, UAC or Windows Update. The launcher sets an execution policy for its own process only.

## Confirmation

| Effect | Confirmation |
|---|---|
| Read-only, opens a Windows tool, creates a report | None. The command text is visible in technician mode and in the command reference |
| Changes system settings or software, or deletes files | A dialog with the description, each step, administrator and restart requirements, and the undo note. **Enter and Escape cancel**; the Run button must be clicked |

A catalog check in the tests fails if any command in either of the lower rows lacks a confirmation or an undo note.

## Administrator rights

OA Guard starts as a normal user. Each command declares whether it needs administrator rights and why. If it does and you are not elevated, nothing runs: you get an explanation and the choice to restart OA Guard as administrator, which triggers the standard Windows UAC prompt. Commands that do not need elevation (for example, clearing your own TEMP folder) run without it.

## Things worth knowing

| Command | Risk |
|---|---|
| Reset TCP/IP stack, Reset Winsock | Not reversible. May remove manual IP settings, or break software that added its own network providers. Restart needed |
| CHKDSK - schedule at restart | Answers "Y" to the schedule prompt for you. The check runs at the next start-up and can take hours; Windows lets you skip it with a key press during the countdown |
| Clear TEMP, Clear Prefetch | Deleted files cannot be restored. Files in use are skipped |
| SFC - scan and repair, DISM - RestoreHealth | Not reversible, but they restore Windows-supplied files |
| Upgrade all apps (winget) | Updates every winget-managed program and accepts the source and package agreements for you |
| Ask Windows Update to run | `usoclient` is not officially documented and may do nothing on some builds |

## Known limits

- The script is not code-signed.
- If Windows asks for a different administrator account when you restart as administrator, the elevated copy runs as that account. Its TEMP folder, Desktop and `%LOCALAPPDATA%` are that account's, so "Clear user TEMP" clears that account's temporary files and the reports are saved to its Desktop, not yours.
- A process started by OA Guard is killed (with its child processes) when you press Stop or close the window, but a command that has already changed something is not rolled back.
- Output is shown as the tools print it; it is not interpreted. A tool that reports success with a zero exit code is shown as success.
- The log records command names and results, never their output. Reports you save may contain your computer name.
