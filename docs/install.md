# Install the latentcolor CLI

The `latentcolor` CLI is a standalone executable. It opens the visible browser
editor through a private loopback bridge and does not need Node.js, Python, or a
package manager.

## Latest version

```sh
curl -LsSf https://raw.githubusercontent.com/dscruggs/latentcolor-extensions/main/install.sh | sh
```

```powershell
irm https://raw.githubusercontent.com/dscruggs/latentcolor-extensions/main/install.ps1 | iex
```

The Unix default is `$HOME/.local/bin`; Windows uses
`%LOCALAPPDATA%\Programs\latentcolor`.

The installer adds that directory to your `PATH` if it is not already there. On
macOS and Linux it adds one line to your zsh, bash or fish startup file and
prints the file it changed. On Windows it updates your user `PATH`. Open a new
terminal and restart any agent app that was already open. For another shell, add
the directory to `PATH` yourself.

To leave `PATH` alone, set `LATENTCOLOR_NO_MODIFY_PATH=1` or pass
`--no-modify-path` (`-NoModifyPath` in PowerShell) to a downloaded installer.

## Pinned version and direct archives

Download the installer first when local review is required:

```sh
curl -LO https://raw.githubusercontent.com/dscruggs/latentcolor-extensions/main/install.sh
sh install.sh --version 0.1.0 --install-dir "$HOME/bin"
```

Every release provides one versioned archive per supported platform, a
checksum manifest, and a release manifest. The installers resolve the current
release, download the matching archive, and verify its SHA-256 before extraction. Then run:

```sh
latentcolor version --json
```

The plugin uses the standalone CLI. You can install the CLI yourself or
explicitly ask your agent to use the official installer before editing.
