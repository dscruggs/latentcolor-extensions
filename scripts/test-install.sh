#!/bin/sh
# Install a stand-in release into temporary home directories and check PATH.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/latentcolor-install-test.XXXXXX")
trap 'rm -rf "$work"' EXIT HUP INT TERM
fail() { echo "FAIL: $*" >&2; exit 1; }
base=/usr/bin:/bin:/usr/sbin:/sbin

# A local curl serves the stand-in release, so the test needs no network.
mkdir "$work/release" "$work/bin"
printf '#!/bin/sh\necho stand-in\n' > "$work/release/latentcolor"
tar -czf "$work/release/archive.tar.gz" -C "$work/release" latentcolor
if command -v shasum >/dev/null; then sum='shasum -a 256'; else sum=sha256sum; fi
digest=$($sum "$work/release/archive.tar.gz" | awk '{print $1}')
for platform in darwin-arm64 darwin-amd64 linux-arm64 linux-amd64; do
  echo "$digest  latentcolor-v1.2.3-$platform.tar.gz"
done > "$work/release/checksums.txt"
cat > "$work/bin/curl" <<EOF
#!/bin/sh
case "\$2" in
  */version.txt) echo 1.2.3 ;;
  */checksums.txt) cp "$work/release/checksums.txt" "\$4" ;;
  *.tar.gz) cp "$work/release/archive.tar.gz" "\$4" ;;
  *) exit 1 ;;
esac
EOF
chmod +x "$work/bin/curl"

run() { # home shell [installer arguments]
  home=$1 shell=$2; shift 2
  env -i HOME="$home" SHELL="$shell" PATH="$work/bin:$base" TMPDIR="$work" sh "$root/install.sh" "$@"
}

# A second install must not repeat the line, and a new shell must find the CLI.
check_shell() { # name profile flags
  shell=$(command -v "$1") || { echo "skip $1 (not installed)"; return; }
  home="$work/$1 home"; mkdir -p "$home"
  printf 'export KEEP=1' > "$home/$2"
  run "$home" "$shell" > "$work/$1.log"
  run "$home" "$shell" >> "$work/$1.log"
  [ "$(grep -c '^# latentcolor$' "$home/$2")" = 1 ] || fail "$1 profile was not changed exactly once"
  grep -qx 'export KEEP=1' "$home/$2" || fail "$1 profile lost its last line"
  found=$(env -i HOME="$home" PATH="$base" "$shell" "$3" 'command -v latentcolor' 2>/dev/null | tail -n 1)
  [ "$found" = "$home/.local/bin/latentcolor" ] || fail "$1 cannot find latentcolor: $found"
  echo "ok $1"
}
if [ "$(uname -s)" = Darwin ]; then check_shell bash .bash_profile -lc; else check_shell bash .bashrc -ic; fi
check_shell zsh .zshrc -ic

home="$work/optout"; mkdir -p "$home"
run "$home" /bin/bash --no-modify-path | grep -q '^Add .* to PATH' || fail 'opt-out gave no reminder'
[ "$(ls -A "$home")" = .local ] || fail 'opt-out changed a startup file'
echo 'ok opt-out'

home="$work/other"; mkdir -p "$home"
run "$home" /bin/tcsh | grep -q '^Add .* to PATH' || fail 'an unknown shell got no reminder'
[ "$(ls -A "$home")" = .local ] || fail 'an unknown shell changed a startup file'
echo 'ok unknown shell'
