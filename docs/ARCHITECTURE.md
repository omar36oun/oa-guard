# Architecture

```
OAGuard.ps1            entry point: loads the three modules, starts the window, handles unexpected errors
Start-OAGuard.cmd      launcher (no administrator rights, no file changes)
src/
  OAGuard.Catalog.ps1  the commands, as data
  OAGuard.Core.ps1     running commands, logging, confirmation text, session report (no UI)
  OAGuard.UI.ps1       the Windows Forms window
tests/Invoke-Tests.ps1
tools/                 screenshots, command table, icon
```

## Decisions

**Commands are data.** Each catalog entry says what it does, its effect (`ReadOnly`, `Creates`, `Changes`, `Deletes`), whether it needs administrator rights and why, whether it needs a restart, and how to undo it. The window, the confirmation and the documentation are all generated from this one place, and a test fails if an entry is incomplete.

**Core has no UI.** `OAGuard.Core.ps1` can be loaded and tested without a window. The window calls it; it never calls the window.

**Steps, not shell chains.** A command is a list of steps. The original chained several actions with `&&`, so one failing step silently skipped the rest. Now every step runs, each result is shown, and the run counts as successful only if every step returned exit code 0.

**Asynchronous, polled output.** Each step is a separate process whose output and error streams are read with `ReadLineAsync`, and a 300 ms timer collects what arrived. Reading both streams at the same time avoids the deadlock that happens when one pipe fills while the program waits on the other. Standard input is closed immediately, so a command that asks a question cannot hang.

**Event handlers read their data from the control.** The original's completion handler used variables that belonged to the function that created it. Those variables no longer existed when the timer fired, so command output was never displayed, no success message appeared, and the timer never stopped. Now each button carries its command in its `Tag`, and run state lives in one place (`$script:UI.Run`).

**Hooks for tests.** The process starter, the administrator check and every dialog can be replaced, so the tests can drive the whole window without a real command or a message box.

**No hidden behaviour.** The launcher does not rewrite the script or hide errors, and it does not pass a blanket execution-policy bypass.
