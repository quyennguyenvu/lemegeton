#!/bin/sh
# Installs the latest Goetia, Agares or Vassago on macOS:
#   curl -fsSL https://lemegeton.app/install.sh | sh -s agares
# Downloaded by curl, the app carries no quarantine flag, so macOS opens it without the
# "Apple could not verify" block. The installer is checked against the release's SHA256SUMS.txt.
# LEMEGETON_DIR picks another install folder; LEMEGETON_OPEN=0 skips opening the app (both for testing).
{ # The shell reads up to the closing brace before it runs anything, so a cut-off download runs nothing.
set -eu

fail() { printf 'lemegeton: %s\n' "$1" >&2; exit 1; }

app=${1:-}
case "$app" in
  goetia) name=Goetia ;;
  agares) name=Agares ;;
  vassago) name=Vassago ;;
  *) fail "say which app: curl -fsSL https://lemegeton.app/install.sh | sh -s goetia|agares|vassago" ;;
esac
[ "$(uname -s)" = Darwin ] || fail "this installer is for macOS; on Windows use the Download button at https://lemegeton.app/$app/"

# Goetia ships one installer per Mac chip; Agares and Vassago ship one for both.
# sysctl, not uname -m: under Rosetta, uname says x86_64 on an Apple Silicon Mac.
want='.dmg'
if [ "$app" = goetia ]; then
  if [ "$(sysctl -n hw.optional.arm64 2>/dev/null)" = 1 ]; then want='-arm64.dmg'; else want='-x64.dmg'; fi
fi

tmp=$(mktemp -d)
mnt="$tmp/mnt"
cleanup() { hdiutil detach "$mnt" -quiet 2>/dev/null || true; rm -rf "$tmp" ${new:+"$new"}; }
trap cleanup EXIT
# An interrupt must exit, or the script runs on after cleanup.
trap 'exit 130' INT TERM

# The release's checksum list names its installers, so it also says which file is the latest.
# This address has no hourly limit, unlike GitHub's API.
base="https://github.com/quyennguyenvu/$app/releases/latest/download"
printf 'Finding the latest %s...\n' "$name"
curl -fsSL -o "$tmp/SHA256SUMS.txt" "$base/SHA256SUMS.txt" \
  || fail "could not get the latest release's SHA256SUMS.txt (offline, or the release has none)"
file='' expected=''
while read -r sum f || [ -n "$sum" ]; do
  f=${f#\*}
  case "$f" in *"$want") file=$f expected=$sum; break ;; esac
done < "$tmp/SHA256SUMS.txt"
[ -n "$file" ] || fail "the latest release lists no *$want installer"
case "$file" in */*|.*) fail "unexpected file name: $file" ;; esac

printf 'Downloading %s...\n' "$file"
curl -fL --progress-bar -o "$tmp/$file" "$base/$file" || fail "download failed"
actual=$(shasum -a 256 "$tmp/$file" | awk '{ print $1 }')
[ "$expected" = "$actual" ] || fail "checksum mismatch for $file; nothing was installed"

hdiutil attach "$tmp/$file" -nobrowse -readonly -noautoopen -mountpoint "$mnt" -quiet || fail "could not open $file"
[ -d "$mnt/$name.app" ] || fail "$file does not contain $name.app"

dir=${LEMEGETON_DIR:-/Applications}
if [ ! -w "$dir" ]; then
  [ -z "${LEMEGETON_DIR:-}" ] || fail "cannot write to $dir"
  dir="$HOME/Applications"
  mkdir -p "$dir"
  printf 'No permission for /Applications; installing to %s instead.\n' "$dir"
fi
dest="$dir/$name.app"
new="$dest.new"

# Copy beside the old app first: a failed copy must leave it untouched.
rm -rf "$new"
ditto "$mnt/$name.app" "$new" || fail "could not copy $name.app to $dir"

# Quit only a copy running from the bundle being replaced, and wait for it to go.
if pkill -f "$dest/Contents/MacOS/" 2>/dev/null; then
  printf 'Quitting the running %s...\n' "$name"
  n=0
  while pgrep -f "$dest/Contents/MacOS/" >/dev/null && [ "$n" -lt 50 ]; do sleep 0.2; n=$((n + 1)); done
fi
rm -rf "$dest" && mv "$new" "$dest" || fail "could not replace $dest"
xattr -dr com.apple.quarantine "$dest" 2>/dev/null || true

printf '%s is installed in %s.\n' "${file%.dmg}" "$dir"
case "$app" in
  agares|vassago) printf 'On first launch, turn %s on under System Settings > Privacy & Security > Accessibility.\n' "$name" ;;
esac
[ "${LEMEGETON_OPEN:-1}" = 0 ] || open "$dest"
}
