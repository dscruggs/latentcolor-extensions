# Install the latentcolor CLI

The `latentcolor` CLI lets you open, edit, and export local photos from
your terminal. Editing requires a WebGPU-capable desktop browser.

## Latest version

```sh
curl -LsSf https://raw.githubusercontent.com/dscruggs/latentcolor-extensions/main/install.sh | sh
```

```powershell
irm https://raw.githubusercontent.com/dscruggs/latentcolor-extensions/main/install.ps1 | iex
```

The Unix default is `$HOME/.local/bin`; Windows uses
`%LOCALAPPDATA%\Programs\latentcolor`.

The installer prints the full path to the CLI and runs `version --json`
to verify the installation.

On macOS and Linux, the installer adds the CLI to your shell's `PATH`
when needed. It prints each file it changes.
Bash uses both `.bashrc` and the first available login file (`.bash_profile`,
`.bash_login` or `.profile`). Zsh uses `.zshrc` and fish uses
`conf.d/latentcolor.fish`. For other shells, put the directory first on
`PATH` yourself. Windows updates the current process and your user `PATH`.

Open a new terminal and restart any agent app that was already open.
Run `latentcolor version --json` to verify that your shell can find the CLI.

To leave `PATH` alone, set `LATENTCOLOR_NO_MODIFY_PATH=1` or pass
`--no-modify-path` (`-NoModifyPath` in PowerShell) to a downloaded installer.

## Custom installation and direct archives

To install the CLI in a different directory, download the installer and
pass `--install-dir` with your preferred path.

```sh
curl -LO https://raw.githubusercontent.com/dscruggs/latentcolor-extensions/main/install.sh
sh install.sh --install-dir "$HOME/bin"
```

Every release provides one versioned archive per supported platform, a
checksum manifest, and a release manifest. The installers resolve the current
release, download the matching archive, and verify its SHA-256 before extraction.
