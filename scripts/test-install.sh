#!/bin/sh
# Install a stand-in release into temporary home directories and check PATH.
set -eu
root=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
# macOS supplies a trailing slash in TMPDIR. Match the installer's absolute
# path before building expected PATH entries, including inherited ones.
work=$(mktemp -d "${TMPDIR:-/tmp}/latentcolor-install-test.XXXXXX")
work=$(CDPATH= cd "$work" && pwd)
trap 'rm -rf "$work"' EXIT HUP INT TERM
fail() { echo "FAIL: $*" >&2; exit 1; }
base=/usr/bin:/bin:/usr/sbin:/sbin

# A local curl serves the stand-in release, so the test needs no network.
mkdir "$work/release" "$work/bin"
printf '#!/bin/sh\n[ "$*" = "version --json" ] || exit 1\necho stand-in\n' > "$work/release/latentcolor"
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

# A stale CLI must neither run during installation nor win in the next shell.
mkdir "$work/old"
printf '#!/bin/sh\nexit 99\n' > "$work/old/latentcolor"
chmod +x "$work/old/latentcolor"

check_empty_path() { # shell startup-file
  env -i HOME="$home" "$1" -c '
    set -eu
    PATH=
    . "$1"
    [ "$PATH" = "$HOME/.local/bin" ] || exit 1
    unset PATH
    . "$1"
    [ "$PATH" = "$HOME/.local/bin" ]
  ' "$1" "$2" || fail "$2 mishandled empty or unset PATH"
}

check_shell() { # name startup-file flags
  shell=$(command -v "$1") || { echo "skip $1 (not installed)"; return; }
  home="$work/$1 home $2"; mkdir -p "$home"
  printf 'export KEEP=1' > "$home/$2"
  destination="$home/.local/bin"
  inherited="$work/old:$destination:$base"
  for attempt in 1 2; do
    env -i HOME="$home" SHELL="$shell" PATH="$work/bin:$inherited" TMPDIR="$work" \
      sh "$root/install.sh" > "$work/install.log"
    grep -qx 'stand-in' "$work/install.log" || fail "$1 did not check the installed CLI"
    grep -q 'finds .*old/latentcolor first' "$work/install.log" || fail "$1 missed a shadowed CLI"
  done
  [ "$(grep -c '^# latentcolor:' "$home/$2")" = 1 ] || fail "$2 was not changed exactly once"
  grep -qx 'export KEEP=1' "$home/$2" || fail "$2 lost its last line"
  check_empty_path "$shell" "$home/$2"
  # A fresh environment and one inherited from a parent both need the new CLI.
  for path in "$base" "$inherited" "$base:$work/old:$destination" "$destination:$base"; do
    found=$(env -i HOME="$home" PATH="$path" "$shell" "$3" 'command -v latentcolor' 2>/dev/null | tail -n 1)
    [ "$found" = "$destination/latentcolor" ] || fail "$2 resolved $found with $path"
  done
  if [ "$3" = -ic ]; then
    nested=$(env -i HOME="$home" PATH="$destination:$inherited" SHELL="$shell" "$shell" -ic \
      '"$SHELL" -ic "printenv PATH"' 2>/dev/null | tail -n 1)
    [ "$nested" = "$destination:$work/old:$base" ] || fail "$1 nested PATH: $nested"
  fi
  echo "ok $1 $2 $3"
}
check_shell bash .bashrc -ic
check_shell bash .bash_profile -lc
check_shell bash .bash_login -lc
check_shell bash .profile -lc
check_shell zsh .zshrc -ic
check_shell zsh .zprofile -lc

for name in bash zsh; do
  shell=$(command -v "$name") || continue
  home="$work/clean-$name"; mkdir -p "$home"
  run "$home" "$shell" > "$work/clean.log"
  for flags in -lc -lic -ic; do
    env -i HOME="$home" PATH="$base" "$shell" "$flags" '
      [ "$(command -v latentcolor)" = "$HOME/.local/bin/latentcolor" ] &&
      [ "$(printf "%s\n" "$PATH" | tr : "\n" | grep -cxF "$HOME/.local/bin")" = 1 ]
    ' >/dev/null 2>&1 || fail "clean $name $flags did not resolve the CLI exactly once"
  done
  echo "ok clean $name login and non-login"
done

if shell=$(command -v zsh); then
  # Upgrade the original .zshrc-only installation from a shell that already finds it.
  home="$work/zsh upgrade"; destination="$home/.local/bin"
  mkdir -p "$destination"
  cp "$work/old/latentcolor" "$destination/"
  {
    printf '\n# latentcolor: %s\n_latentcolor_bin="%s"\n' "$destination" "$destination"
    cat <<'PROFILE'
_latentcolor_path=":$PATH:"
while [ "${_latentcolor_path#*":$_latentcolor_bin:"}" != "$_latentcolor_path" ]; do
  _latentcolor_path="${_latentcolor_path%%":$_latentcolor_bin:"*}:${_latentcolor_path#*":$_latentcolor_bin:"}"
done
export PATH="$_latentcolor_bin${_latentcolor_path%:}"
unset _latentcolor_path _latentcolor_bin
export KEEP=1
PROFILE
  } > "$home/.zshrc"
  upgrade() {
    env -i HOME="$home" SHELL="$shell" PATH="$destination:$work/bin:$base" TMPDIR="$work" \
      sh "$root/install.sh" "$@" > "$work/upgrade.log"
  }
  cp "$home/.zshrc" "$work/original"
  upgrade --no-modify-path
  cmp "$destination/latentcolor" "$work/release/latentcolor" || fail 'upgrade kept stale binary'
  cmp "$home/.zshrc" "$work/original" && [ ! -e "$home/.zprofile" ] || fail 'upgrade ignored opt-out'
  upgrade
  check_empty_path "$shell" "$home/.zshrc"
  check_empty_path "$shell" "$home/.zprofile"
  grep -qx 'export KEEP=1' "$home/.zshrc" || fail 'upgrade lost user settings'
  sed 's/^unset _latentcolor_path .*/unset _latentcolor_path/' "$work/original" > "$work/edited"
  cp "$work/edited" "$home/.zshrc"
  upgrade
  cmp "$home/.zshrc" "$work/edited" || fail 'upgrade rewrote a hand-edited block'

  home="$work/manual"; destination="$home/.local/bin"
  mkdir -p "$destination"
  printf '%s\n' 'export PATH="$HOME/.local/bin:$PATH"' > "$home/.zshrc"
  cp "$home/.zshrc" "$work/manual-rc"
  upgrade
  cmp "$home/.zshrc" "$work/manual-rc" && [ ! -e "$home/.zprofile" ] || fail 'changed a working manual PATH'
  echo 'ok zsh upgrade'
fi

if command -v fish >/dev/null; then
  home="$work/fish home"; mkdir -p "$home"
  shell=$(command -v fish)
  run "$home" "$shell" > "$work/fish.log"
  found=$(env -i HOME="$home" PATH="$work/old:$home/.local/bin:$base" "$shell" -c 'command -v latentcolor')
  [ "$found" = "$home/.local/bin/latentcolor" ] || fail "fish resolved $found"
  echo 'ok fish'
fi

home="$work/relative"; mkdir -p "$home" "$work/elsewhere/bin"
(
  cd "$home"
  env -i HOME="$home" SHELL=/bin/bash CDPATH="$work/elsewhere" PATH="$work/bin:$base" TMPDIR="$work" \
    sh "$root/install.sh" --install-dir bin > "$work/relative.log"
)
[ -x "$home/bin/latentcolor" ] && [ ! -e "$work/elsewhere/bin/latentcolor" ] || fail 'CDPATH redirected the install'
grep -qF "$home/bin" "$home/.bashrc" || fail 'relative PATH was not made absolute'
echo 'ok relative install with CDPATH'

home="$work/optout"; mkdir -p "$home"
run "$home" /bin/bash --no-modify-path | grep -q '^Add .* to PATH' || fail 'opt-out gave no reminder'
[ "$(ls -A "$home")" = .local ] || fail 'opt-out changed a startup file'
echo 'ok opt-out'

home="$work/other"; mkdir -p "$home"
run "$home" /bin/tcsh | grep -q '^Add .* to PATH' || fail 'an unknown shell got no reminder'
[ "$(ls -A "$home")" = .local ] || fail 'an unknown shell changed a startup file'
echo 'ok unknown shell'
