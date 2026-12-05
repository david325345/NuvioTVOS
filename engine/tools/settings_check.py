"""Opens each extension's settings screen on the desktop engine and prints it.

    python3 settings_check.py <engine jar folder> <data folder> <plugin.cs3>...

Exits 1 when an extension that has a settings screen shows none (its Compose screen, among others, didn't compose).
"""
import json
import subprocess
import sys
import threading
import time


def run(jars, data, plugin):
    proc = subprocess.Popen(
        ["java", "-Xmx1g", "-cp", jars + "/*", "dev.akash.cs3engine.jvm.MainKt", "--stdio", data],
        stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open(data + "/stderr.log", "a"), text=True, bufsize=1)
    responses, windows, closed = {}, [], []

    def read():
        for line in proc.stdout:
            try:
                message = json.loads(line)
            except ValueError:
                continue
            if "id" in message and ("result" in message or "error" in message):
                responses[message["id"]] = message
            elif message.get("event") == "ui":
                windows[:] = message.get("windows", [])
            elif message.get("event") == "uiClosed":
                closed.append(message)

    threading.Thread(target=read, daemon=True).start()

    def call(number, method, params, timeout):
        proc.stdin.write(json.dumps({"id": number, "method": method, "params": params}) + "\n")
        proc.stdin.flush()
        start = time.time()
        while number not in responses and time.time() - start < timeout:
            time.sleep(0.05)
        return responses.get(number, {})

    try:
        loaded = call(1, "loadPlugin", {"path": plugin}, 900)
        if "error" in loaded:
            return False, "load failed: " + loaded["error"].get("message", "")
        if not loaded.get("result", {}).get("hasSettings"):
            return True, "no settings screen"
        opened = call(2, "openSettings", {"path": plugin}, 120)
        if "error" in opened:
            return False, "open failed: " + opened["error"].get("message", "")
        time.sleep(1.5)
        if not windows:
            return False, "no window: " + json.dumps(closed)[:300]
        lines = []

        def show(node, depth):
            words = " ".join(f'{key}="{node[key][:50]}"' for key in ("text", "label", "hint") if node.get(key))
            lines.append("  " * depth + f"{node['kind']} {words}".rstrip())
            for child in node.get("children", []):
                show(child, depth + 1)

        show(windows[-1]["root"], 1)
        call(3, "closeUi", {"session": opened["result"]["session"], "force": True}, 30)
        return True, "\n".join(lines[:30])
    finally:
        try:
            proc.stdin.close()
        except OSError:
            pass
        time.sleep(0.5)
        proc.kill()


def main():
    jars, data, plugins = sys.argv[1], sys.argv[2], sys.argv[3:]
    failed = 0
    for plugin in plugins:
        ok, text = run(jars, data, plugin)
        name = plugin.rsplit("/", 1)[-1]
        print(f"{'OK' if ok else 'FAILED'} {name}\n{text}\n", flush=True)
        failed += 0 if ok else 1
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
