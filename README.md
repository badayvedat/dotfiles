# dotfiles

Configure text selection at the zsh prompt.

## Requirements

- Bash
- zsh
- macOS for system clipboard shortcuts

## Install

Clone this repository.
Run one command from the repository directory:

| Command | Action |
| --- | --- |
| `./install.sh all` | Install both configurations. |
| `./install.sh rex` | Install only Rex shortcuts. |
| `./install.sh zsh` | Install only zsh selection support. |

Keep the repository in the same location after installation.
Open a new zsh session to activate selection.

You can run the installer again.
It does not overwrite unrelated files.
If it reports a conflict, move the conflicting file before you retry.

## Shortcuts

| Keys | Action |
| --- | --- |
| Esc, then lowercase w | Copy the zsh selection to the system clipboard. |
| Esc, then Ctrl+W | Cut the zsh selection to the system clipboard. |
| Shift+Left/Right | Select characters. |
| Shift+Option+Left/Right | Select words. |
| Shift+Cmd+Left/Right | Select text to the start or end of the line. |

Type or paste to replace selected text.
Press Backspace or Delete to delete selected text.
Move without Shift to clear the selection.
Option and Cmd movement keep their normal behavior.
Ctrl+C still interrupts commands.

## Scope

Selection works at the zsh prompt in any terminal that sends the matching key sequences.
It supports Emacs mode and vi insert mode.

## Optional Rex shortcuts

The `rex` configuration adds Ctrl+Cmd+Left/Right for tab navigation and Cmd+X to cut the zsh selection.
Cmd+C copies mouse-selected terminal text.

## Attribution

The zsh selection widget and tests are adapted from [Brume](https://github.com/jeremy-prt/brume) (MIT License, © 2026 The Brume Authors).
