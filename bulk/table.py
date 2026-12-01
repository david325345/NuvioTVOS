"""Joins the bulk test's JSON lines (run.py's, one file per job) into one table, results.csv, and
prints a summary (Markdown) and every row (BULKROW|<json>, for reading the job's log).

usage: python3 table.py <dir with results-*.jsonl> <results.csv>
"""
import collections
import csv
import glob
import json
import os
import sys

COLUMNS = ["name", "repo", "language", "types", "verdict", "category", "stage", "links", "subtitles", "items",
           "source", "seconds", "convertSeconds", "classes", "stubbed", "lostClasses", "browser", "flags", "problem"]


def verdict(row):
    if row.get("ok"):
        return "works"
    return {"bridge": "bridge", "needs a browser": "needs a browser", "timeout": "timeout",
            "engine crashed": "bridge", "harness": "harness"}.get(row.get("category"), "site or extension")


def main():
    rows = []
    for path in sorted(glob.glob(os.path.join(sys.argv[1], "results-*.jsonl"))):
        with open(path, encoding="utf-8") as lines:
            rows += [json.loads(line) for line in lines if line.strip()]
    rows.sort(key=lambda row: (row.get("repo") or "", row.get("name") or ""))
    with open(sys.argv[2], "w", newline="", encoding="utf-8") as out:
        writer = csv.writer(out)
        writer.writerow(COLUMNS)
        for row in rows:
            row["verdict"] = verdict(row)
            values = []
            for column in COLUMNS:
                value = row.get(column)
                if isinstance(value, list):
                    value = "; ".join(str(v) for v in value)
                if column == "problem" and value:
                    value = str(value).split("\n")[0][:300]
                values.append("" if value is None else value)
            writer.writerow(values)

    total = len(rows)
    verdicts = collections.Counter(row["verdict"] for row in rows)
    print(f"## CS3Bridge bulk test: {verdicts['works']} of {total} extensions gave links\n")
    print("| Verdict | Extensions |\n|---|---|")
    for name, count in verdicts.most_common():
        print(f"| {name} | {count} |")
    print("\n| Where it stopped | Extensions |\n|---|---|")
    for name, count in collections.Counter(f"{r.get('stage')}: {r.get('category')}" for r in rows if not r.get("ok")).most_common(15):
        print(f"| {name} | {count} |")
    print("\n| Language | Works | All |\n|---|---|---|")
    languages = collections.defaultdict(lambda: [0, 0])
    for row in rows:
        languages[row.get("language") or "-"][1] += 1
        languages[row.get("language") or "-"][0] += 1 if row.get("ok") else 0
    for name, (good, every) in sorted(languages.items(), key=lambda item: -item[1][1])[:15]:
        print(f"| {name} | {good} | {every} |")
    bridge = [row for row in rows if row["verdict"] == "bridge"]
    if bridge:
        print("\n### The bridge's own failures\n")
        problems = collections.Counter(str(row.get("problem") or "").split("\n")[0][:160] for row in bridge)
        for problem, count in problems.most_common(20):
            print(f"- {count} × `{problem}`")
    stubbed = [row for row in rows if row.get("stubbed")]
    if stubbed:
        print(f"\n{len(stubbed)} extensions have methods left out by the converter.")
    for row in rows:
        sys.stderr.write("BULKROW|" + json.dumps(row, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
