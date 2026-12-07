#!/usr/bin/env python3
import re
import subprocess
import sys

delete = len(sys.argv) > 1 and sys.argv[1] in ("-d", "--delete")
raw = subprocess.check_output(["cliphist", "list"])
rows = raw.decode(errors="replace").splitlines()
display = []
mapping = {}

for line in rows:
    match = re.match(r"^(\d+)\s+\[\[ binary data (.+) \]\]$", line)
    if match:
        shown = f"{match.group(1)}   [image] {match.group(2)}"
    else:
        shown = line
    display.append(shown)
    mapping[shown] = line

args = ["fuzzel", "--dmenu"]
args.append("--prompt=del > " if delete else "--placeholder=Type to search clipboard")
chosen = subprocess.run(args, input=("\n".join(display) + "\n").encode(), stdout=subprocess.PIPE).stdout.decode(errors="replace").rstrip("\n")
if not chosen:
    raise SystemExit(0)

original = mapping.get(chosen, chosen).encode()
if delete:
    subprocess.run(["cliphist", "delete"], input=original, check=False)
else:
    decoded = subprocess.check_output(["cliphist", "decode"], input=original)
    subprocess.run(["wl-copy"], input=decoded, check=False)
