#!/usr/bin/env bash
# Runs install.sh offline against a fake release, piped in as visitors run it: a bad download is refused,
# a failed copy or a cut-off script keeps the old app, and Goetia's build follows the chip.
set -u
cd "$(dirname "$0")/.."
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
mkdir -p "$t/bin" "$t/nocopy" "$t/chip" "$t/src/Vassago.app"
echo new > "$t/src/Vassago.app/new"
hdiutil create -quiet -srcfolder "$t/src" -volname Vassago -format UDZO "$t/Vassago-9.9.9.dmg"
sum=$(shasum -a 256 "$t/Vassago-9.9.9.dmg" | awk '{ print $1 }')

# A stand-in curl that serves $FIX for the release's own addresses, and fails for any other.
cat > "$t/bin/curl" <<'EOF'
#!/bin/sh
while [ $# -gt 1 ]; do [ "$1" = -o ] && out=$2; shift; done
case "$1" in
  "https://github.com/quyennguyenvu/$APP/releases/latest/download/"*) cp "$FIX/${1##*/}" "$out" 2>/dev/null ;;
  *) exit 22 ;;
esac
EOF
printf '#!/bin/sh\nexit 1\n' > "$t/nocopy/ditto"
# Rosetta: uname reports an Intel Mac, and only sysctl knows the real chip.
printf '#!/bin/sh\n[ "$1" = -s ] && echo Darwin || echo x86_64\n' > "$t/chip/uname"
printf '#!/bin/sh\necho "$ARM64"\n' > "$t/chip/sysctl"
chmod +x "$t/bin/curl" "$t/nocopy/ditto" "$t/chip/uname" "$t/chip/sysctl"

fail=0
# run <app> [extra PATH folder]: pipes $script (default install.sh) into sh; sets $out and $code.
run() {
  out=$(cat "${script:-install.sh}" | PATH="${2:+$2:}$t/bin:$PATH" APP=$1 FIX="$t" LEMEGETON_DIR="$t/dest" LEMEGETON_OPEN=0 sh -s "$1" 2>&1); code=$?
}
# check <old|new> <case> [extra PATH folder]: the app the install folder must hold afterwards.
check() {
  rm -rf "$t/dest"; mkdir -p "$t/dest/Vassago.app"; echo old > "$t/dest/Vassago.app/old"
  run vassago "${3:-}"
  [ "$code" = 0 ] && got=new || got=old
  [ "$got" = "$1" ] && [ -f "$t/dest/Vassago.app/$1" ] && [ "$(ls "$t/dest")" = Vassago.app ] && return
  echo "FAIL $2: exit $code"; echo "$out"; fail=1
}

check old "no SHA256SUMS.txt in the release"
echo "0000000000000000000000000000000000000000000000000000000000000000  Vassago-9.9.9.dmg" > "$t/SHA256SUMS.txt"
check old "wrong checksum"
echo "$sum  Vassago-9.9.9.exe" > "$t/SHA256SUMS.txt"
check old "no installer listed"
echo "$sum  Vassago-9.9.9.dmg" > "$t/SHA256SUMS.txt"
check new "good release"
check old "the copy fails" "$t/nocopy"
# The download ends right after the old app's delete: none of the script may have run.
awk '{ if (i = index($0, "rm -rf \"$dest\"")) { printf "%s", substr($0, 1, i + 13); exit } print }' install.sh > "$t/cut.sh"
script="$t/cut.sh" check old "a download cut off mid-script"

printf '%s\n' "$sum  Goetia-9.9.9-arm64.dmg" "$sum  Goetia-9.9.9-x64.dmg" > "$t/SHA256SUMS.txt"
for chip in 1:arm64 0:x64; do
  ARM64=${chip%:*} run goetia "$t/chip"
  case "$out" in
    *"Downloading Goetia-9.9.9-${chip#*:}.dmg"*) ;;
    *) echo "FAIL Goetia build on ${chip#*:} hardware"; echo "$out"; fail=1 ;;
  esac
done

[ "$fail" = 0 ] && echo "install.sh ok"
exit "$fail"
