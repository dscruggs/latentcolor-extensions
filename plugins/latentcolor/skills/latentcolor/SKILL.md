---
name: latentcolor
description: Use when the user asks to edit, inspect, or export a local image or project with Latentcolor, or to install or update its CLI.
---

# Latentcolor

Before first use, check that `latentcolor --help` lists `skill show`.
If it does not, stop before editing and offer the update below.
At the start of each editing task, run `latentcolor skill show` and follow
the returned guide. Use that same executable for the whole task.

If the CLI is missing or incompatible, offer help. Install or update only
on explicit request using
the [official installation guide](https://github.com/dscruggs/latentcolor-extensions/blob/main/docs/install.md).
Verify with `version --json` and `skill show` using the executable path the
installer printed. Keep using that path if the shell finds an older copy.
