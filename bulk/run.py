"""Runs CloudStream extensions through CS3Bridge's engine on a desktop JVM, one after another, and
writes one JSON line per extension: whether it gave links, and where and why it stopped.

The engine is the one the Apple TV runs (the "CS3Bridge engine" workflow's jars), started with
its desktop entry point (--stdio: one JSON request per line in, one response per line out). Each
extension goes download -> loadPlugin -> a title (the first of its main page's first section, or
a search) -> load -> loadLinks, as the test app does. There is no browser here: the engine's
requests for one (webRequest: a bot check to clear, a page to resolve) are answered "couldn't",
and the result says the extension asked.

usage: python3 run.py <engine jars dir> <plugins.json> <out.jsonl> [--shard i --shards n] [--only name,...]
"""
import argparse
import glob
import json
import os
import queue
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import traceback
import urllib.error
import urllib.parse
import urllib.request

UA = "Mozilla/5.0 (X11; Linux x86_64) CS3Bridge bulk test"

# A title to search for when an extension has no main page, by its first type.
QUERIES = {
    "Anime": "Naruto", "AnimeMovie": "Naruto", "OVA": "Naruto",
    "TvSeries": "Breaking Bad", "AsianDrama": "Squid Game", "Cartoon": "Tom and Jerry",
    "Documentary": "Planet Earth", "Movie": "Inception", "Live": "news", "Torrent": "Inception",
}

# Errors that say the engine (the bridge), not the site, is missing something.
BRIDGE = ("NoClassDefFoundError", "ClassNotFoundException", "NoSuchMethodError", "NoSuchFieldError",
          "AbstractMethodError", "VerifyError", "IncompatibleClassChangeError", "LinkageError",
          "UnsatisfiedLinkError", "ClassFormatError", "UnsupportedOperationException: CS3Bridge")


class EngineGone(Exception):
    pass


class Engine:
    """The engine process; calls wait for their answer, events are handled as they come."""

    def __init__(self, jars, data, log):
        classpath = os.pathsep.join(sorted(glob.glob(os.path.join(jars, "*.jar"))))
        self.proc = subprocess.Popen(
            ["java", "-Xmx1536m", "-cp", classpath, "dev.akash.cs3engine.jvm.MainKt", "--stdio", data],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=log, text=True, encoding="utf-8", bufsize=1)
        self.answers = {}
        self.lock = threading.Lock()
        self.next = 0
        self.web = []
        threading.Thread(target=self._read, daemon=True).start()

    def _read(self):
        for line in self.proc.stdout:
            line = line.strip()
            if not line.startswith("{"):
                continue
            try:
                message = json.loads(line)
            except ValueError:
                continue
            if message.get("event") == "webRequest":
                op = message.get("op") or "solve"
                self.web.append(op)
                # No browser: "a webReply without the answer's fields means the app couldn't".
                if op in ("solve", "fetch", "resolve", "eval"):
                    self.send("webReply", {"rid": message.get("rid")})
                continue
            if "event" in message:
                continue
            box = self.answers.get(message.get("id"))
            if box is not None:
                box.put(message)
        for box in list(self.answers.values()):
            box.put(None)

    def send(self, method, params, box=None):
        """Writes one request; its answer goes to [box] if one is given. The reader thread sends too."""
        with self.lock:
            self.next += 1
            ident = self.next
            if box is not None:
                self.answers[ident] = box
            try:
                self.proc.stdin.write(json.dumps({"id": ident, "method": method, "params": params}) + "\n")
                self.proc.stdin.flush()
            except (BrokenPipeError, OSError):
                raise EngineGone("the engine is gone")
        return ident

    def call(self, method, params, timeout):
        box = queue.Queue()
        ident = self.send(method, params, box)
        try:
            message = box.get(timeout=timeout)
        except queue.Empty:
            raise TimeoutError(f"{method}: no answer in {timeout} s")
        finally:
            self.answers.pop(ident, None)
        if message is None:
            raise EngineGone(f"{method}: the engine ended")
        error = message.get("error")
        if error:
            trace = error.get("trace") or ""
            raise RuntimeError(f"{method}: {error.get('type')}: {error.get('message')}\n{trace[:1500]}")
        result = message.get("result")
        return result if isinstance(result, dict) else {"value": result}

    def stop(self):
        try:
            self.proc.stdin.close()
        except OSError:
            pass
        try:
            self.proc.wait(timeout=10)
        except subprocess.TimeoutExpired:
            self.proc.kill()


def download(url, folder):
    os.makedirs(folder, exist_ok=True)
    target = os.path.join(folder, os.path.basename(url.split("?")[0]) or "plugin.cs3")
    # Some repositories name their files with spaces ("CNC Verse.cs3"): the URL wants them escaped.
    parts = urllib.parse.urlsplit(url)
    url = urllib.parse.urlunsplit(parts._replace(path=urllib.parse.quote(urllib.parse.unquote(parts.path))))
    request = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(request, timeout=60) as response, open(target, "wb") as out:
        shutil.copyfileobj(response, out)
    return target


def link_data(details):
    data = details.get("dataUrl")
    if isinstance(data, str) and data:
        return data
    episodes = details.get("episodes")
    if isinstance(episodes, list):
        for episode in episodes:
            if isinstance(episode, dict) and isinstance(episode.get("data"), str):
                return episode["data"]
    if isinstance(episodes, dict):
        for group in episodes.values():
            for episode in group or []:
                if isinstance(episode, dict) and isinstance(episode.get("data"), str):
                    return episode["data"]
    return None


def category(text):
    lower = text.lower()
    if any(mark.lower() in lower for mark in BRIDGE):
        return "bridge"
    if "no answer in" in lower or "timeoutexception" in lower or "timed out" in lower:
        return "timeout"
    if "unknownhost" in lower or "unable to resolve" in lower:
        return "site: unknown host"
    if any(mark in lower for mark in ("ssl", "certificate", "handshake")):
        return "site: TLS"
    if any(mark in lower for mark in ("sockettimeout", "connectexception", "connection reset", "eofexception",
                                      "too many follow-up", "protocolexception")):
        return "site: network"
    if "no items" in lower or "no results" in lower:
        return "site: nothing found"
    if "no links" in lower or "gave nothing" in lower or "returned nothing" in lower:
        return "site: no links"
    return "extension error"


def run_one(engine, plugin, work):
    row = {"name": plugin["name"], "repo": plugin["repo"], "language": plugin.get("language"),
           "types": plugin.get("types"), "flags": plugin.get("flags"), "ok": False, "stage": "download"}
    begin = time.time()
    engine.web.clear()
    path = None
    try:
        path = download(plugin["url"], os.path.join(work, "plugins"))
        row["stage"] = "loadPlugin"
        loaded = engine.call("loadPlugin", {"path": path, "url": plugin["url"]}, 900)
        notes = loaded.get("notes") or {}
        row["convertSeconds"] = round((notes.get("convertMs") or 0) / 1000, 1)
        row["classes"] = notes.get("dexClasses")
        if notes.get("stubbedMethods"):
            row["stubbed"] = notes["stubbedMethods"]
        if notes.get("jvmClasses") is not None and notes.get("jvmClasses") != notes.get("dexClasses"):
            row["lostClasses"] = (notes.get("dexClasses") or 0) - (notes.get("jvmClasses") or 0)
        providers = loaded.get("providers") or []
        row["providers"] = len(providers)
        if not providers:
            raise RuntimeError("the extension registered no provider")
        provider = providers[0]
        name = provider.get("name")
        items = []
        sections = provider.get("sections") or []
        if provider.get("hasMainPage") and sections:
            row["stage"] = "mainPage"
            row["source"] = "mainPage"
            page = engine.call("mainPage", {"provider": name, "section": sections[0], "plugin": path}, 90)
            for section in page.get("sections") or []:
                items += [item for item in section.get("items") or [] if isinstance(item.get("url"), str)]
                if section.get("error"):
                    row["mainPageError"] = str(section["error"])[:300]
        if not items:
            types = provider.get("types") or plugin.get("types") or []
            query = next((QUERIES[t] for t in types if t in QUERIES), "Inception")
            row["stage"] = "search"
            row["source"] = f"search {query}"
            found = engine.call("search", {"provider": name, "query": query, "plugin": path}, 90)
            items = [item for item in found.get("items") or [] if isinstance(item.get("url"), str)]
        row["items"] = len(items)
        if not items:
            raise RuntimeError(row.get("mainPageError") or "no items")
        last = None
        for index, item in enumerate(items[:2]):
            try:
                row["stage"] = "load"
                details = engine.call("load", {"provider": name, "url": item["url"], "plugin": path}, 90)
                data = link_data(details)
                if data is None:
                    raise RuntimeError("load gave nothing for loadLinks")
                row["stage"] = "loadLinks"
                links = engine.call("loadLinks", {"provider": name, "data": data, "timeoutMs": 60000, "plugin": path}, 150)
                row["links"] = len(links.get("links") or [])
                row["subtitles"] = len(links.get("subtitles") or [])
                if not row["links"]:
                    raise RuntimeError("no links")
                row["ok"] = True
                row["item"] = index + 1
                last = None
                break
            except (TimeoutError, EngineGone):
                raise
            except Exception as error:  # noqa: BLE001 — an item that gave nothing: the next one may
                last = error
                if not any(mark in str(error) for mark in ("no links", "gave nothing", "returned nothing")):
                    break
        if last is not None:
            raise last
    except EngineGone as error:
        row["problem"] = str(error)
        row["category"] = "engine crashed"
        raise_after = error
    except Exception as error:  # noqa: BLE001
        text = str(error) if not isinstance(error, urllib.error.URLError) else f"download: {error}"
        row["problem"] = text[:2000]
        row["category"] = category(text)
        raise_after = None
    else:
        raise_after = None
    row["seconds"] = round(time.time() - begin, 1)
    web = sorted(set(engine.web))
    if web:
        row["browser"] = web
        if not row["ok"] and row.get("category") != "bridge":
            row["category"] = "needs a browser"
    if path:
        try:
            engine.call("unloadPlugin", {"path": path}, 30)
        except Exception:  # noqa: BLE001
            pass
    return row, raise_after


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("jars")
    parser.add_argument("plugins")
    parser.add_argument("out")
    parser.add_argument("--shard", type=int, default=0)
    parser.add_argument("--shards", type=int, default=1)
    parser.add_argument("--only", default="")
    args = parser.parse_args()
    plugins = json.load(open(args.plugins, encoding="utf-8"))
    if args.only:
        wanted = set(args.only.split(","))
        plugins = [p for p in plugins if p["name"] in wanted]
    mine = [p for i, p in enumerate(plugins) if i % args.shards == args.shard]
    work = tempfile.mkdtemp(prefix="cs3bulk-")
    log = open(os.path.join(os.path.dirname(os.path.abspath(args.out)), f"engine-{args.shard}.log"), "w")
    engine = None
    with open(args.out, "w", encoding="utf-8") as out:
        for number, plugin in enumerate(mine, 1):
            if engine is None:
                engine = Engine(args.jars, os.path.join(work, "data"), log)
                engine.call("hello", {}, 120)
            try:
                row, gone = run_one(engine, plugin, work)
            except Exception:  # noqa: BLE001 — the harness's own failure, kept as a row
                row, gone = {"name": plugin["name"], "repo": plugin["repo"], "ok": False, "stage": "harness",
                             "category": "harness", "problem": traceback.format_exc()[-1500:]}, True
            out.write(json.dumps(row, ensure_ascii=False) + "\n")
            out.flush()
            print(f"[{args.shard}] {number}/{len(mine)} {'ok ' if row['ok'] else 'no '} {row['name']}: "
                  f"{row.get('category') or str(row.get('links')) + ' links'} ({row.get('seconds')} s)", flush=True)
            # A timeout leaves the extension's call running; a fresh engine for the next one.
            if gone or row.get("category") == "timeout":
                engine.stop()
                engine = None
    if engine is not None:
        engine.stop()


if __name__ == "__main__":
    sys.exit(main())
