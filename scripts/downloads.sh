#!/usr/bin/env bash
# Downloads per release, from GitHub's counters. "installers" counts the .dmg and .exe files, from the
# Download buttons, install.sh and the apps' own updates alike; "install.sh" counts SHA256SUMS.txt,
# which only install.sh fetches, so it is how often the installer ran. Needs gh, signed in.
set -euo pipefail
{
  printf 'app\trelease\tinstallers\tinstall.sh\n'
  for app in goetia agares vassago; do
    gh api --paginate "repos/quyennguyenvu/$app/releases" --jq ".[] | [\"$app\", .tag_name,
      ([.assets[] | select(.name | test(\"\\\\.(dmg|exe)$\")) | .download_count] | add // 0),
      ([.assets[] | select(.name == \"SHA256SUMS.txt\") | .download_count] | add // 0)] | @tsv"
  done | awk -F'\t' '{ print; i[$1] += $3; s[$1] += $4 } END { for (a in i) print a "\tTOTAL\t" i[a] "\t" s[a] }'
} | column -t -s $'\t'
