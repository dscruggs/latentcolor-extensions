<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/brand/latentcolor-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/brand/latentcolor-banner-light.svg">
    <img alt="latentcolor" src="assets/brand/latentcolor-banner-light.svg" width="560">
  </picture>
</p>

# latentcolor extensions

[Latentcolor](https://latentcolor.com) is a professional photo editor that
runs locally in your browser. This repository distributes the `latentcolor`
CLI and the shared plugin for Antigravity, Codex, Claude Code, and Cursor.

## Quick start

1. [Install the CLI](#install) on the computer where you edit photos.
2. [Add the plugin](https://latentcolor.com/docs/cli/installation/) to your agent.
3. Ask your agent to edit a local photo.

> Open this photo in Latentcolor, lift the shadows, and warm the highlights
> slightly. Leave it open so I can fine-tune it.

The CLI uses a private editor by default. Ask for a visible workspace to
review edits as your agent makes them.

## Install

Run the installer for your platform to install or update the CLI.

**macOS and Linux** ([review install.sh](install.sh))

```sh
curl -LsSf https://raw.githubusercontent.com/dscruggs/latentcolor-extensions/main/install.sh | sh
```

**Windows PowerShell** ([review install.ps1](install.ps1))

```powershell
Invoke-RestMethod 'https://raw.githubusercontent.com/dscruggs/latentcolor-extensions/main/install.ps1' | Invoke-Expression
```

The installer checks the archive's SHA-256 checksum against `checksums.txt`
from the same [release](https://github.com/dscruggs/latentcolor-extensions/releases)
before unpacking it. Open a new terminal and run `latentcolor version --json`
to verify the installation. The plugin requires CLI 0.4.0 or later.

## Documentation

- [Installation and plugin setup](https://latentcolor.com/docs/cli/installation/)
- [CLI guides and command reference](https://latentcolor.com/docs/cli/)
- [Privacy and GenAI](https://latentcolor.com/privacy#genai)

Run `latentcolor guide` to read the editing guide your agent uses.
Your agent provider handles prompts, file paths, images, and command output
you share with the agent under its own privacy settings.

## License

The installers, documentation, and plugin package are [MIT licensed](LICENSE).
The `latentcolor` editor and CLI source are proprietary.
