#!/usr/bin/env python3
"""The list of pictures for the guides (fork only): every category's top, then every setting
a guide can link to, with the guides' own link (see link_settings_guides.py), as
scripts/guide-shots.sh reads it: "name<TAB>link or category<TAB>seconds to wait".

  python3 scripts/guide-shots-list.py > scripts/guide-shots.tsv
"""

import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from link_settings_guides import load_index, target  # noqa: E402

CATEGORIES = ["Account & Profiles", "Appearance", "Layout & Discovery", "Integrations",
              "Playback", "Subtitle Style", "Advanced", "About"]
# Checked first: the ones the preview showed.
FIRST = ["usenet_add_server", "usenet_prefer_own_title", "tvos_settings_manage_badges",
         "tvos_settings_auto_select_stream"]


def slug(*parts):
    text = "-".join(p for p in parts if p)
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")[:90]


def main():
    entries, pages = load_index()
    rows, names = [], set()

    def add(name, link, wait):
        base, n = name, 2
        while name in names:
            name, n = f"{base}-{n}", n + 1
        names.add(name)
        rows.append(f"{name}\t{link}\t{wait}")

    for category in CATEGORIES:
        add(slug("category", category), category, 14)
    shots = []
    for entry in entries:
        link = target(entry, entries)
        page_names = [pages.get(p, p) for p in entry.get("pages", [])]
        editor = (entry.get("editor") or {}).get("titleText", "")
        name = slug(entry["category"], *page_names, editor, entry.get("groupText") or "", entry["titleText"])
        wait = 17 + len(page_names) + (2 if editor else 0)
        order = FIRST.index(link) if link in FIRST else len(FIRST)
        shots.append((order, name, link, wait))
    for _, name, link, wait in sorted(shots, key=lambda s: s[0]):
        add(name, link, wait)
    print("\n".join(rows))


if __name__ == "__main__":
    main()
