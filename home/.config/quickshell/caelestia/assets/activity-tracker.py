#!/usr/bin/env python3
"""Small local activity recorder for the Caelestia activity dashboard."""

import json
import os
import subprocess
import time
from datetime import datetime
from pathlib import Path


INTERVAL = 10
STATE = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "caelestia/activity.json"


def active_app():
    try:
        raw = subprocess.check_output(["hyprctl", "activewindow", "-j"], text=True, stderr=subprocess.DEVNULL)
        data = json.loads(raw)
        return data.get("initialClass") or data.get("class") or "Desktop"
    except (OSError, subprocess.SubprocessError, json.JSONDecodeError):
        return "Desktop"


def load():
    try:
        return json.loads(STATE.read_text())
    except (OSError, json.JSONDecodeError):
        return {"days": {}}


def save(data):
    STATE.parent.mkdir(parents=True, exist_ok=True)
    tmp = STATE.with_suffix(".tmp")
    tmp.write_text(json.dumps(data, separators=(",", ":")))
    tmp.replace(STATE)


def main():
    data = load()
    last = time.monotonic()
    while True:
        now = datetime.now()
        day = now.date().isoformat()
        app = active_app()
        elapsed = max(0, min(INTERVAL * 2, time.monotonic() - last))
        last = time.monotonic()
        record = data.setdefault("days", {}).setdefault(day, {"total": 0, "apps": {}, "hours": [0] * 24})
        record["total"] += elapsed
        record["apps"][app] = record["apps"].get(app, 0) + elapsed
        record["hours"][now.hour] += elapsed
        # Keep the local file small without losing the recent heatmap.
        for old in sorted(data["days"])[:-180]:
            del data["days"][old]
        save(data)
        time.sleep(INTERVAL)


if __name__ == "__main__":
    main()
