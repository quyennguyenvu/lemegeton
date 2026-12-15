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

# Held for an app that updates itself: nothing is swapped until the go-ahead file appears or the
# app is quit. A stand-in app runs from the install folder, and a stand-in open records its call.
printf '#!/bin/sh\necho opened > "$FIX/opened"\n' > "$t/bin/open"
chmod +x "$t/bin/open"
# held <release|quit> <case>
held() {
  rm -rf "$t/dest" "$t/go" "$t/opened"; mkdir -p "$t/dest/Vassago.app/Contents/MacOS"; echo old > "$t/dest/Vassago.app/old"
  printf '#!/bin/sh\nwhile :; do sleep 1; done\n' > "$t/dest/Vassago.app/Contents/MacOS/Vassago"
  chmod +x "$t/dest/Vassago.app/Contents/MacOS/Vassago"
  "$t/dest/Vassago.app/Contents/MacOS/Vassago" & app=$!
  cat install.sh | PATH="$t/bin:$PATH" APP=vassago FIX="$t" LEMEGETON_DIR="$t/dest" LEMEGETON_HOLD="$t/go" sh -s vassago > "$t/held.out" 2>&1 & job=$!
  n=0; until grep -q 'Ready to install' "$t/held.out" 2>/dev/null || [ "$n" -ge 50 ]; do sleep 0.2; n=$((n + 1)); done
  sleep 1
  if [ ! -f "$t/dest/Vassago.app/old" ] || ! kill -0 "$job" 2>/dev/null; then echo "FAIL $2: did not wait"; cat "$t/held.out"; fail=1; fi
  if [ "$1" = release ]; then touch "$t/go"; want=yes; else kill "$app" 2>/dev/null; want=no; fi
  wait "$job"; code=$?
  kill "$app" 2>/dev/null; wait "$app" 2>/dev/null
  [ -f "$t/opened" ] && opened=yes || opened=no
  [ "$code" = 0 ] && [ -f "$t/dest/Vassago.app/new" ] && [ "$opened" = "$want" ] && return
  echo "FAIL $2: exit $code, opened $opened"; cat "$t/held.out"; fail=1
}
held release "held until the go-ahead file appears, then installed and opened"
held quit "held until the app is quit, then installed and left closed"

# The swap fails after the script has quit the running app: that app, still in place, is opened again and
# not left closed. A stand-in rm refuses to remove the app, as files owned by another account would.
mkdir -p "$t/noswap"
printf '#!/bin/sh\ncase "$*" in "-rf $FIX/dest/Vassago.app") exit 1 ;; esac\nexec /bin/rm "$@"\n' > "$t/noswap/rm"
chmod +x "$t/noswap/rm"
rm -rf "$t/dest" "$t/opened"; mkdir -p "$t/dest/Vassago.app/Contents/MacOS"; echo old > "$t/dest/Vassago.app/old"
printf '#!/bin/sh\nwhile :; do sleep 1; done\n' > "$t/dest/Vassago.app/Contents/MacOS/Vassago"
chmod +x "$t/dest/Vassago.app/Contents/MacOS/Vassago"
"$t/dest/Vassago.app/Contents/MacOS/Vassago" & app=$!
out=$(cat install.sh | PATH="$t/noswap:$t/bin:$PATH" APP=vassago FIX="$t" LEMEGETON_DIR="$t/dest" sh -s vassago 2>&1); code=$?
kill "$app" 2>/dev/null; wait "$app" 2>/dev/null
[ -f "$t/opened" ] && opened=yes || opened=no
if [ "$code" = 0 ] || [ ! -f "$t/dest/Vassago.app/old" ] || [ "$opened" != yes ]; then
  echo "FAIL the swap fails after the app was quit: exit $code, opened again: $opened"; echo "$out"; fail=1
fi
case "$out" in *"Quitting the running"*"could not replace"*) ;; *) echo "FAIL the failed swap did not come after the quit"; echo "$out"; fail=1 ;; esac

# An app that runs the script itself is the script's ancestor, which a plain pgrep leaves out, as pkill does.
# The wait must see it all the same. The stand-in app pipes the script into sh as its own child and stays up.
# under <release|quit> <case>: after the go-ahead the swap goes on under the running app, which pkill spares.
# Quit instead, and the script outlives the app and installs without it.
under() {
  rm -rf "$t/dest" "$t/go" "$t/held.code" "$t/held.out"; mkdir -p "$t/dest/Vassago.app/Contents/MacOS"; echo old > "$t/dest/Vassago.app/old"
  printf '#!/bin/sh\ncat install.sh | sh -s vassago > "$FIX/held.out" 2>&1\necho "$?" > "$FIX/held.code"\nwhile :; do sleep 1; done\n' > "$t/dest/Vassago.app/Contents/MacOS/Vassago"
  chmod +x "$t/dest/Vassago.app/Contents/MacOS/Vassago"
  PATH="$t/bin:$PATH" APP=vassago FIX="$t" LEMEGETON_DIR="$t/dest" LEMEGETON_HOLD="$t/go" LEMEGETON_OPEN=0 "$t/dest/Vassago.app/Contents/MacOS/Vassago" & app=$!
  n=0; until grep -q 'Ready to install' "$t/held.out" 2>/dev/null || [ "$n" -ge 50 ]; do sleep 0.2; n=$((n + 1)); done
  sleep 1
  if [ ! -f "$t/dest/Vassago.app/old" ] || [ -f "$t/held.code" ]; then echo "FAIL $2: did not wait"; cat "$t/held.out"; fail=1; fi
  if [ "$1" = release ]; then touch "$t/go"; else kill "$app" 2>/dev/null; wait "$app" 2>/dev/null; fi
  n=0; until grep -q 'is installed in' "$t/held.out" 2>/dev/null || [ "$n" -ge 50 ]; do sleep 0.2; n=$((n + 1)); done
  sleep 0.5
  [ -f "$t/dest/Vassago.app/new" ] || { echo "FAIL $2: not installed"; cat "$t/held.out"; fail=1; }
  if [ "$1" = release ]; then
    # The app lives through the swap and reads the script's status.
    if [ "$(cat "$t/held.code" 2>/dev/null)" != 0 ] || ! kill -0 "$app" 2>/dev/null; then echo "FAIL $2: the app did not outlive the swap"; cat "$t/held.out"; fail=1; fi
    kill "$app" 2>/dev/null; wait "$app" 2>/dev/null
  fi
}
under release "held by the app that runs it, then installed under it"
under quit "held by the app that runs it, then installed once that app is quit"

# An update must be signed like the app it replaces, where that app's signer wrote a requirement. One that
# codesign made up, as for an app signed ad hoc, names that build alone and is not compared.
# plant <folder> <old|new> [codesign arguments]: a Vassago.app that codesign can sign, signed ad hoc when arguments follow.
plant() {
  d=$1 mark=$2; shift 2
  rm -rf "$d"; mkdir -p "$d/Vassago.app/Contents/MacOS" "$d/Vassago.app/Contents/Resources"
  cp /usr/bin/true "$d/Vassago.app/Contents/MacOS/Vassago"
  # The copy would still carry Apple's signature, and with it a requirement.
  codesign --remove-signature "$d/Vassago.app/Contents/MacOS/Vassago"
  printf '<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Vassago</string><key>CFBundleIdentifier</key><string>test.vassago</string></dict></plist>\n' > "$d/Vassago.app/Contents/Info.plist"
  echo "$mark" > "$d/Vassago.app/Contents/Resources/$mark"
  [ $# = 0 ] || codesign -s - "$@" "$d/Vassago.app" 2>/dev/null
}
# signed <old|new> <case>: releases the app in $t/sig/src; the app in $t/sig/dest must then be that one.
signed() {
  rm -f "$t/sig/Vassago-9.9.9.dmg"
  hdiutil create -quiet -srcfolder "$t/sig/src" -volname Vassago -format UDZO "$t/sig/Vassago-9.9.9.dmg"
  echo "$(shasum -a 256 "$t/sig/Vassago-9.9.9.dmg" | awk '{ print $1 }')  Vassago-9.9.9.dmg" > "$t/sig/SHA256SUMS.txt"
  out=$(cat install.sh | PATH="$t/bin:$PATH" APP=vassago FIX="$t/sig" LEMEGETON_DIR="$t/sig/dest" LEMEGETON_OPEN=0 sh -s vassago 2>&1); code=$?
  [ "$code" = 0 ] && got=new || got=old
  [ "$got" = "$1" ] && [ -f "$t/sig/dest/Vassago.app/Contents/Resources/$1" ] && [ "$(ls "$t/sig/dest")" = Vassago.app ] && return
  echo "FAIL $2: exit $code"; echo "$out"; fail=1
}
plant "$t/sig/dest" old -r='designated => identifier "test.vassago"'
plant "$t/sig/src" new -i test.other
signed old "an app signed unlike the one installed"
case "$out" in *"not signed like"*) ;; *) echo "FAIL the refusal does not say why"; echo "$out"; fail=1 ;; esac
plant "$t/sig/src" new -i test.vassago
signed new "an app signed like the one installed"
plant "$t/sig/dest" old -i test.vassago
signed new "another build over an app signed ad hoc"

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
