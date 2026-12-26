#!/bin/sh
set -eu

repo='dscruggs/latentcolor-extensions'
version=''
destination=${LATENTCOLOR_INSTALL_DIR:-"$HOME/.local/bin"}
modify_path=yes
case "${LATENTCOLOR_NO_MODIFY_PATH:-}" in ''|0) ;; *) modify_path=no ;; esac
usage='Usage: install.sh [--version VERSION] [--install-dir DIRECTORY] [--no-modify-path]'
while [ "$#" -gt 0 ]; do
  case "$1" in
    --version) version=$2; shift 2 ;;
    --install-dir) destination=$2; shift 2 ;;
    --no-modify-path) modify_path=no; shift ;;
    --help|-h) echo "$usage"; exit 0 ;;
    *) echo "$usage" >&2; exit 2 ;;
  esac
done
case "$(uname -s)" in Darwin) os=darwin ;; Linux) os=linux ;; *) echo 'Unsupported operating system.' >&2; exit 1 ;; esac
case "$(uname -m)" in arm64|aarch64) arch=arm64 ;; x86_64|amd64) arch=amd64 ;; *) echo 'Unsupported processor architecture.' >&2; exit 1 ;; esac
command -v curl >/dev/null && command -v tar >/dev/null || { echo 'curl and tar are required.' >&2; exit 1; }
if command -v shasum >/dev/null; then checksum='shasum -a 256'; elif command -v sha256sum >/dev/null; then checksum=sha256sum; else echo 'A SHA-256 tool is required.' >&2; exit 1; fi
tmp=$(mktemp -d "${TMPDIR:-/tmp}/latentcolor-install.XXXXXX")
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
if [ -n "$version" ]; then
  case "$version" in v*) tag=$version ;; *) tag="v$version" ;; esac
else
  version=$(curl -fsSL "https://github.com/$repo/releases/latest/download/version.txt" | tr -d '\r\n')
  case "$version" in
    [0-9]*.[0-9]*.[0-9]*) tag="v$version" ;;
    *) echo 'Latest release version is invalid.' >&2; exit 1 ;;
  esac
fi
archive="latentcolor-${tag}-${os}-${arch}.tar.gz"
sums=checksums.txt
base="https://github.com/$repo/releases/download/$tag"
curl -fsSL "$base/$sums" -o "$tmp/checksums.txt"
curl -fsSL "$base/$archive" -o "$tmp/$archive"
expected=$(awk -v name="$archive" '$2 == name { print $1 }' "$tmp/checksums.txt")
actual=$(cd "$tmp" && $checksum "$archive" | awk '{print $1}')
[ -n "$expected" ] && [ "$expected" = "$actual" ] || { echo 'Checksum verification failed.' >&2; exit 1; }
tar -xzf "$tmp/$archive" -C "$tmp"
[ -f "$tmp/latentcolor" ] || { echo 'Archive has no latentcolor executable.' >&2; exit 1; }
mkdir -p "$destination"
destination=$(cd "$destination" && pwd)
install -m 755 "$tmp/latentcolor" "$destination/latentcolor"
echo "Installed $destination/latentcolor"

# Choose the file that the user's shell reads in a new terminal.
profile=''
line="export PATH=\"$destination:\$PATH\""
case "${SHELL:-}" in
  */zsh) profile="${ZDOTDIR:-$HOME}/.zshrc" ;;
  */bash)
    profile="$HOME/.bashrc"
    # Terminals on macOS start login shells, which skip .bashrc.
    if [ "$os" = darwin ]; then
      profile="$HOME/.bash_profile"
      for candidate in .bash_profile .bash_login .profile; do
        if [ -f "$HOME/$candidate" ]; then profile="$HOME/$candidate"; break; fi
      done
    fi
    ;;
  */fish)
    profile="${XDG_CONFIG_HOME:-$HOME/.config}/fish/conf.d/latentcolor.fish"
    line="fish_add_path \"$destination\""
    ;;
esac
# These characters would change meaning inside the quoted line.
case "$destination" in *[\"\$\`\\:]*) profile='' ;; esac

add_to_profile() {
  mkdir -p "$(dirname "$profile")" 2>/dev/null &&
    { printf '\n# latentcolor\n%s\n' "$line" >> "$profile"; } 2>/dev/null
}

case ":$PATH:" in
  *":$destination:"*) echo 'Run: latentcolor version --json' ;;
  *)
    if [ "$modify_path" = no ] || [ -z "$profile" ]; then
      echo "Add $destination to PATH, then run: latentcolor version --json"
    elif grep -qxF "$line" "$profile" 2>/dev/null; then
      echo "$profile already adds it to PATH. Open a new terminal and run: latentcolor version --json"
    elif add_to_profile; then
      echo "Added $destination to PATH in $profile"
      echo 'Open a new terminal and run: latentcolor version --json'
      echo 'Restart any agent app that is already open.'
    else
      echo "Could not update $profile. Add $destination to PATH, then run: latentcolor version --json"
    fi
    ;;
esac
