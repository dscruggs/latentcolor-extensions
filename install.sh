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
destination=$(CDPATH= cd "$destination" && pwd)
install -m 755 "$tmp/latentcolor" "$destination/latentcolor"
binary="$destination/latentcolor"
printf 'Installed %s\n' "$binary"
"$binary" version --json

resolved=$(command -v latentcolor || :)
if [ "$resolved" = "$binary" ]; then exit 0; fi
if [ -n "$resolved" ]; then
  printf 'This shell finds %s first. Use %s for this installation.\n' "$resolved" "$binary"
fi
# Do not interpolate shell syntax or PATH separators into startup files.
case "$destination" in *[\"\$\`\\:]*|*'
'*) modify_path=no ;; esac
case "${SHELL:-}" in */bash|*/zsh|*/fish) ;; *) modify_path=no ;; esac
if [ "$modify_path" = no ]; then
  printf 'Add %s to PATH before other copies of latentcolor.\n' "$destination"
  exit 0
fi

# Keep the directory first even if a login file or a parent shell already
# included it later. Remove its previous position before prepending it.
marker="# latentcolor: $destination"
setup='_latentcolor_bin="'"$destination"'"
_latentcolor_path=":$PATH:"
while [ "${_latentcolor_path#*":$_latentcolor_bin:"}" != "$_latentcolor_path" ]; do
  _latentcolor_path="${_latentcolor_path%%":$_latentcolor_bin:"*}:${_latentcolor_path#*":$_latentcolor_bin:"}"
done
export PATH="$_latentcolor_bin${_latentcolor_path%:}"
unset _latentcolor_path _latentcolor_bin'

add_to_profile() {
  if grep -qxF "$marker" "$1" 2>/dev/null; then
    printf '%s already configures PATH.\n' "$1"
  elif mkdir -p "$(dirname "$1")" 2>/dev/null &&
    { printf '\n%s\n%s\n' "$marker" "$setup" >> "$1"; } 2>/dev/null; then
    printf 'Added %s to PATH in %s\n' "$destination" "$1"
  else
    printf 'Could not update %s. Add %s to PATH manually.\n' "$1" "$destination"
  fi
}

case "$SHELL" in
  */zsh) add_to_profile "${ZDOTDIR:-$HOME}/.zshrc" ;;
  */bash)
    # Bash reads only the first existing login file. A new .bash_profile
    # would hide an existing .profile. Non-login terminals read .bashrc.
    profile="$HOME/.bash_profile"
    for candidate in .bash_profile .bash_login .profile; do
      if [ -f "$HOME/$candidate" ]; then profile="$HOME/$candidate"; break; fi
    done
    add_to_profile "$profile"
    add_to_profile "$HOME/.bashrc"
    ;;
  */fish)
    setup="fish_add_path --path --move \"$destination\""
    add_to_profile "${XDG_CONFIG_HOME:-$HOME/.config}/fish/conf.d/latentcolor.fish"
    ;;
esac
echo 'Open a new terminal and restart any agent app that is already open.'
