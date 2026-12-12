#!/bin/sh
# Installs the latest Goetia, Agares or Vassago on macOS:
#   curl -fsSL https://lemegeton.app/install.sh | sh -s agares
# Downloaded by curl, the app carries no quarantine flag, so macOS opens it without the
# "Apple could not verify" block. The installer is checked against the release's SHA256SUMS.txt.
# LEMEGETON_DIR picks another install folder; LEMEGETON_OPEN=0 skips opening the app (both for testing).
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
want='.dmg'
if [ "$app" = goetia ]; then
  case "$(uname -m)" in arm64) want='-arm64.dmg' ;; *) want='-x64.dmg' ;; esac
fi

tmp=$(mktemp -d)
mnt="$tmp/mnt"
cleanup() { hdiutil detach "$mnt" -quiet 2>/dev/null || true; rm -rf "$tmp"; }
trap cleanup EXIT INT TERM

printf 'Finding the latest %s...\n' "$name"
curl -fsSL -H 'Accept: application/vnd.github+json' -o "$tmp/release.json" \
  "https://api.github.com/repos/quyennguyenvu/$app/releases/latest" \
  || fail "could not reach GitHub (offline, or rate-limited: try again in an hour)"
field() { plutil -extract "$1" raw -o - "$tmp/release.json" 2>/dev/null; }

tag=$(field tag_name) || fail "GitHub's answer had no release"
file='' url='' sums=''
i=0
while n=$(field "assets.$i.name"); do
  u=$(field "assets.$i.browser_download_url")
  case "$n" in
    SHA256SUMS.txt) sums=$u ;;
    *"$want") [ -z "$file" ] && { file=$n; url=$u; } ;;
  esac
  i=$((i + 1))
done
[ -n "$url" ] || fail "release $tag has no *$want installer"
[ -n "$sums" ] || fail "release $tag has no SHA256SUMS.txt, so the download cannot be checked"
# Only ever fetch from this app's own release repo, whatever the API answered.
base="https://github.com/quyennguyenvu/$app/releases/download/"
case "$url" in "$base"*) ;; *) fail "unexpected download address: $url" ;; esac
case "$sums" in "$base"*) ;; *) fail "unexpected checksum address: $sums" ;; esac
case "$file" in */*|.*) fail "unexpected file name: $file" ;; esac

printf 'Downloading %s %s...\n' "$name" "$tag"
curl -fL --progress-bar -o "$tmp/$file" "$url" || fail "download failed"
curl -fsSL -o "$tmp/SHA256SUMS.txt" "$sums" || fail "could not download SHA256SUMS.txt"
expected=$(awk -v f="$file" '$2 == f || $2 == "*" f { print $1 }' "$tmp/SHA256SUMS.txt")
actual=$(shasum -a 256 "$tmp/$file" | awk '{ print $1 }')
[ -n "$expected" ] || fail "SHA256SUMS.txt does not list $file"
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

# Quit only a copy running from the bundle being replaced, and wait for it to go.
if pkill -f "$dest/Contents/MacOS/" 2>/dev/null; then
  printf 'Quitting the running %s...\n' "$name"
  n=0
  while pgrep -f "$dest/Contents/MacOS/" >/dev/null && [ "$n" -lt 50 ]; do sleep 0.2; n=$((n + 1)); done
fi
rm -rf "$dest"
ditto "$mnt/$name.app" "$dest" || fail "could not copy $name.app to $dir"
xattr -dr com.apple.quarantine "$dest" 2>/dev/null || true

printf '%s %s is installed in %s.\n' "$name" "$tag" "$dir"
case "$app" in
  agares|vassago) printf 'On first launch, turn %s on under System Settings > Privacy & Security > Accessibility.\n' "$name" ;;
esac
[ "${LEMEGETON_OPEN:-1}" = 0 ] || open "$dest"
