# Install the latentcolor CLI

The `latentcolor` CLI is a standalone executable. It needs no Node.js, Python
or package manager. Editing requires a WebGPU-capable desktop browser.

## Latest version

```sh
curl -LsSf https://raw.githubusercontent.com/dscruggs/latentcolor-extensions/main/install.sh | sh
```

```powershell
irm https://raw.githubusercontent.com/dscruggs/latentcolor-extensions/main/install.ps1 | iex
```

The Unix default is `$HOME/.local/bin`; Windows uses
`%LOCALAPPDATA%\Programs\latentcolor`.

The installer prints the full executable path and runs `version --json` with
that path. Keep it handy if a terminal or agent still finds an older copy.

On macOS and Linux, the installer updates your shell startup files when the
command is missing or resolves to another copy. It prints each file it changes.
Bash uses both `.bashrc` and the first available login file (`.bash_profile`,
`.bash_login` or `.profile`). Zsh uses `.zshrc` and fish uses
`conf.d/latentcolor.fish`. For other shells, put the directory first on
`PATH` yourself. Windows updates the current process and your user `PATH`.

Open a new terminal and restart any agent app that was already open.
If `latentcolor version --json` still shows another version or schema hash,
use the printed executable path for every command. For example, with the
default install directory, check the installed copy directly.

```sh
"$HOME/.local/bin/latentcolor" version --json
```

```powershell
& "$env:LOCALAPPDATA\Programs\latentcolor\latentcolor.exe" version --json
```

The marketplace plugins require `latentcolor skill show`. Check that
`latentcolor --help` lists it, then run it to read the installed guide.
If the installed copy lacks this command, rerun the latest installer above.
Use the printed path if your shell still finds an older version.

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
release, download the matching archive, and verify its SHA-256 before extraction.

The plugin uses the standalone CLI. You can install the CLI yourself or
explicitly ask your agent to use the official installer before editing.
