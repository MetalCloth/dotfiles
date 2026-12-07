#!/bin/sh
set -eu

source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
target_dir=${1:-"$HOME/.local/bin"}
mkdir -p "$target_dir"
install -m 755 "$source_dir/usb_watch.py" "$target_dir/usb-watch"
printf 'Installed usb-watch to %s/usb-watch\n' "$target_dir"
