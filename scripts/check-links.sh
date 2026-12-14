#!/usr/bin/env bash
# Every local file a page references must exist, with the id a #anchor names; every remote URL must answer 200.
set -u
cd "$(dirname "$0")/.."
fail=0
remote=$(mktemp)
for page in index.html */index.html; do
  dir=$(dirname "$page")
  for url in $(grep -oE '(href|src|srcset)="[^"]+"' "$page" | sed -E 's/^[a-z]+="//; s/"$//; s/&amp;/\&/g' | sort -u); do
    case "$url" in
      http*) echo "$url" >> "$remote" ;;
      *)
        f="$dir/${url%%#*}"
        case "$f" in */) f="${f}index.html" ;; esac
        [ -f "$f" ] || { echo "FAIL missing $url (in $page)"; fail=1; continue; }
        case "$url" in *"#"*) grep -q "id=\"${url#*#}\"" "$f" || { echo "FAIL no id for $url (in $page)"; fail=1; } ;; esac
        ;;
    esac
  done
done
for url in $(sort -u "$remote"); do
  code=$(curl -sL -o /dev/null -w '%{http_code}' --max-time 20 "$url")
  [ "$code" = 200 ] || { echo "FAIL $code $url"; fail=1; }
done
rm -f "$remote"
[ "$fail" = 0 ] && echo "all links ok"
exit "$fail"
