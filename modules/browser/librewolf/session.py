"""Ensure the main LibreWolf window (most tabs) is restored on next launch.

Firefox only restores the windows open at shutdown. Windows closed earlier
are moved to `_closedWindows`, so closing the main window before an empty
one makes the empty one the restored session. This moves the window with
the most tabs back into the restored set and drops windows holding only
blank tabs.
"""

import json
import os
import sys

import lz4.block

MAGIC = b"mozLz40\0"
BLANK_URLS = {"about:newtab", "about:home", "about:blank", "about:privatebrowsing"}


def is_blank(window):
    for tab in window.get("tabs", []):
        entries = tab.get("entries", [])
        if not entries:
            continue
        index = min(max(tab.get("index", len(entries)), 1), len(entries))
        if entries[index - 1].get("url") not in BLANK_URLS:
            return False
    return True


def fix(session):
    windows = session.get("windows", [])
    closed = session.get("_closedWindows", [])
    candidates = windows + closed
    if not candidates:
        return False

    main = max(candidates, key=lambda w: len(w.get("tabs", [])))
    if not any(w is main for w in closed):
        return False

    session["_closedWindows"] = [w for w in closed if w is not main]
    for key in ("closedAt", "closedId", "_shouldRestore"):
        main.pop(key, None)

    session["windows"] = [main] + [w for w in windows if not is_blank(w)]
    session["selectedWindow"] = 1
    return True


def main(path):
    try:
        with open(path, "rb") as f:
            data = f.read()
    except FileNotFoundError:
        return
    if not data.startswith(MAGIC):
        return

    session = json.loads(lz4.block.decompress(data[len(MAGIC) :]))
    if not fix(session):
        return

    payload = json.dumps(session, separators=(",", ":")).encode()
    tmp = path + ".fixup.tmp"
    with open(tmp, "wb") as f:
        f.write(MAGIC + lz4.block.compress(payload))
    os.replace(tmp, path)
    print(f"Restored main window into {path}")


if __name__ == "__main__":
    main(sys.argv[1])
