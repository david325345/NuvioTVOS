#!/bin/bash
# Pictures for the guides (fork only): opens Nuvio in a tvOS simulator at each setting of a
# list (`-NuvioGuideShot`, see GuideShot.swift) and saves a picture of it (JPEG, 1600 wide).
#   scripts/guide-shots.sh <NuvioTV.app> <list.tsv> <output folder> <simulator udid> [originals folder]
# The list: one shot per line, "name<TAB>setting link or category<TAB>seconds to wait", and
# what to switch on first if the row shows only then ("<TAB>p2p,grid", GuideShot.applySetup)
# (scripts/guide-shots-list.py makes it). With GUIDE_SHOTS_PUSH (a git URL), the folder goes to
# its guide-shots-out branch (or GUIDE_SHOTS_BRANCH) every 40 pictures, so they can be looked at while the rest are taken.
# The screenshots themselves (PNG, as the simulator takes them) go to the originals folder.
set -euo pipefail
app="$1"; list="$2"; out="$3"; udid="$4"; originals="${5:-$(mktemp -d)}"
bundle=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$app/Info.plist")
mkdir -p "$out" "$originals"
raw="$originals"

publish() {
  [ -n "${GUIDE_SHOTS_PUSH:-}" ] || return 0
  (
    cd "$out"
    [ -d .git ] || git init -q -b guide-shots-out
    git add -A
    git -c user.name=github-actions -c user.email=github-actions@users.noreply.github.com \
      commit -qm "Guide pictures ($(ls -1 *.jpg 2>/dev/null | wc -l | tr -d ' '))" || true
    git push -qf "$GUIDE_SHOTS_PUSH" "HEAD:refs/heads/${GUIDE_SHOTS_BRANCH:-guide-shots-out}" || echo "::warning::Couldn't push the pictures."
  )
}

xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" -b
xcrun simctl ui "$udid" appearance dark 2>/dev/null || true
xcrun simctl install "$udid" "$app"
# What became of each jump (GuideShot.report): reached, stand-in, not shown…
outcome_file="$(xcrun simctl get_app_container "$udid" "$bundle" data 2>/dev/null || echo /nonexistent)/Library/Caches/guide-shot.txt"
echo "Outcomes: $outcome_file"
count=0
while IFS=$'\t' read -r name target wait setup || [ -n "${name:-}" ]; do
  [[ -z "${name:-}" || "$name" == \#* ]] && continue
  echo "· $name ($target)"
  xcrun simctl terminate "$udid" "$bundle" 2>/dev/null || true
  rm -f "$outcome_file"
  sleep 1
  # One that fails doesn't stop the rest.
  extra=()
  if [ -n "${setup:-}" ]; then extra=(-NuvioGuideShotSetup "$setup"); fi
  if ! xcrun simctl launch "$udid" "$bundle" -NuvioGuideShot "$target" ${extra[@]+"${extra[@]}"} >/dev/null; then
    echo "::warning::$name: Nuvio didn't launch."
    continue
  fi
  sleep "${wait:-11}"
  if xcrun simctl io "$udid" screenshot --type=png "$raw/$name.png" >/dev/null; then
    sips -s format jpeg -s formatOptions 82 --resampleWidth 1600 "$raw/$name.png" --out "$out/$name.jpg" >/dev/null \
      || echo "::warning::$name: the picture couldn't be converted."
  else
    echo "::warning::$name: no picture."
  fi
  printf '%s\t%s\t%s\n' "$name" "$target" "$(cat "$outcome_file" 2>/dev/null || echo -)" >> "$out/outcomes.tsv"
  count=$((count + 1))
  if (( count % 40 == 0 )); then publish; fi
done < "$list"
publish
ls "$out" | wc -l
