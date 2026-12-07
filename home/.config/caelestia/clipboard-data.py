#!/usr/bin/env python3
import json
import os
import re
import shutil
import subprocess
import sys

runtime = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
cache = os.path.join(runtime, "quickshell", "clipboard-thumbnails")
os.makedirs(cache, exist_ok=True)

def rows():
    output = subprocess.check_output(["cliphist", "list"]).decode(errors="replace")
    result = []
    for line in output.splitlines():
        match = re.match(r"^(\d+)\s+(.*)$", line)
        if not match:
            continue
        ident, value = match.groups()
        binary = re.match(r"\[\[ binary data (.+) \]\]$", value)
        if binary:
            path = os.path.join(cache, f"{ident}.png")
            if not os.path.exists(path):
                with open(path, "wb") as image:
                    subprocess.run(["cliphist", "decode"], input=line.encode(), stdout=image, check=False)
            result.append({"id": ident, "kind": "image", "label": binary.group(1), "source": f"file://{path}"})
        else:
            result.append({"id": ident, "kind": "text", "label": value, "source": ""})
    print(json.dumps(result))

def act(action, ident):
    output = subprocess.check_output(["cliphist", "list"]).decode(errors="replace")
    line = next((row for row in output.splitlines() if row.startswith(ident + "\t") or row.startswith(ident + " ")), None)
    if not line:
        return
    if action == "delete":
        subprocess.run(["cliphist", "delete"], input=line.encode(), check=False)
    else:
        decoded = subprocess.check_output(["cliphist", "decode"], input=line.encode())
        subprocess.run(["wl-copy"], input=decoded, check=False)

if len(sys.argv) == 1 or sys.argv[1] == "--list":
    rows()
elif len(sys.argv) == 3 and sys.argv[1] in ("--copy-id", "--delete-id"):
    act("delete" if sys.argv[1] == "--delete-id" else "copy", sys.argv[2])
