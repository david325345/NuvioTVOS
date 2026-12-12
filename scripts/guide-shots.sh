#!/bin/bash
# Pictures for the guides (fork only): opens Nuvio in a tvOS simulator at each setting of a
# list (`-NuvioGuideShot`, see GuideShot.swift) and saves a screenshot of it.
#   scripts/guide-shots.sh <NuvioTV.app> <list.tsv> <output folder> <simulator udid>
# The list: one shot per line, "name<TAB>setting link or category<TAB>seconds to wait".
set -euo pipefail
app="$1"; list="$2"; out="$3"; udid="$4"
bundle=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$app/Info.plist")
mkdir -p "$out"
xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" -b
xcrun simctl ui "$udid" appearance dark 2>/dev/null || true
xcrun simctl install "$udid" "$app"
while IFS=$'\t' read -r name target wait || [ -n "${name:-}" ]; do
  [[ -z "${name:-}" || "$name" == \#* ]] && continue
  echo "· $name ($target)"
  xcrun simctl terminate "$udid" "$bundle" 2>/dev/null || true
  sleep 1
  xcrun simctl launch "$udid" "$bundle" -NuvioGuideShot "$target" >/dev/null
  sleep "${wait:-10}"
  xcrun simctl io "$udid" screenshot --type=png "$out/$name.png" >/dev/null
done < "$list"
ls -la "$out"
