# Changelog

## Unreleased

- README: build status badge, a short technical highlights section and a third-party statement.
- `docs/SAFETY.md`: documents what happens when elevation uses a different administrator account.

## 4.1 (first public version)

A review of 4.0 found the problems below. This version fixes them.

### Fixed

- **Command output was never shown.** The code that handled a finished command used variables belonging to the function that started it. They no longer existed when it ran, so output, the success message and the report entry were lost, and the timer kept firing. Run state is now kept in one place, and a test runs real harmless commands and checks the output.
- **No confirmation.** One click could run network resets or delete files. Every command that changes the system or deletes files now shows a confirmation with its steps, administrator and restart needs, and undo note. Enter and Escape cancel.
- **Misleading "Safe" labels.** Every command was marked safe, including network resets, `chkdsk /f /r` and upgrading all software. Each command now states its real effect.
- **"Quick Fix" reset Winsock and TCP/IP and deleted files in one click.** It is now a safe set: flush DNS, delete your temporary files and a read-only system file scan. The network resets remain available separately, with warnings.
- **Chained commands skipped the rest after a failure.** A command is now a list of steps; each runs and reports its own exit code.
- **Possible deadlock.** Output was read to the end before errors. Both streams are now read at the same time, and keyboard input is closed so a command cannot wait forever.
- **Everything ran as administrator, hidden.** The program now starts as a normal user, says which commands need administrator rights and why, and offers to restart elevated.
- **The launcher rewrote the script on every start and ran with `-ExecutionPolicy Bypass`.** The new launcher changes nothing and uses `RemoteSigned` for its own process.
- **The header advertised "Security & Policy Bypass".** Removed; the program does not bypass anything.
- **The Report button did nothing, and the log recorded only starts.** The report now works and is saved to a file; the log records confirmations, cancellations and results.
- **Log on the Desktop.** Logs and reports are in `%LOCALAPPDATA%\OAGuard`.

### Changed

- "Disk Cleanup" now opens the Windows tool instead of running `cleanmgr /sagerun:1`, which depends on a profile that may not exist.
- "Show disk usage" uses PowerShell instead of the deprecated `wmic`.
- "Windows Update" section renamed "Updates", because most of it is winget.
- The system drive is no longer hard-coded as `C:`.
- Reports go to the user's real Desktop folder, which may be redirected.
- Added a Stop button, a session report, SFC verify-only, and a pointer to the command reference in the README.
- Split into catalog, core logic and window, with tests.
- Removed emoji from the interface.

### Documentation

The 4.0 README described features that the script did not have (Arabic and Hebrew descriptions, a saved session report, a "never freezes" claim). The README now describes only what the code does.

## 4.0

The original script, kept as the first commit. Earlier versions (1.0 to 3.0) were not kept in version control.
