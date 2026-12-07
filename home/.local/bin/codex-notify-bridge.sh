#!/usr/bin/env bash
set -euo pipefail

session_root="$HOME/.codex/sessions"
log_file="${XDG_CACHE_HOME:-$HOME/.cache}/codex-desktop/launcher.log"
last_id=""

latest_task_id() {
    find "$session_root" -type f -name '*.jsonl' -mmin -10 -print0 2>/dev/null |
        xargs -0 -r tail -n 80 2>/dev/null |
        grep '"type":"task_complete"' |
        tail -n 1 |
        sed -n 's/.*"turn_id":"\([^"]*\)".*/\1/p'
}

last_id="$(latest_task_id)"

while sleep 2; do
    task_id="$(latest_task_id)"
    [ -n "$task_id" ] || continue
    [ "$task_id" = "$last_id" ] && continue
    last_id="$task_id"
    sleep 3
    grep -Fq "turnId=$task_id" "$log_file" && continue
    /usr/bin/notify-send -u normal -a Codex \
        "Codex task finished" \
        "Open Codex to review the result."
done
