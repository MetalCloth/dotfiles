#!/usr/bin/env fish

# wsswap.fish - Swap current workspace with neighbor (left or right)
# Usage: wsswap.fish <left|right>

if test (count $argv) -ne 1
    echo "Usage: wsswap.fish <left|right>"
    exit 1
end

set dir $argv[1]
set step 1
test "$dir" = "left"; and set step -1

set current (hyprctl activeworkspace -j | jq '.id')
set target (math "$current + $step")

# Don't swap if target would be < 1
if test "$target" -lt 1
    exit 0
end

# Get addresses of windows on each workspace
set current_addrs (hyprctl clients -j | jq -r --argjson id "$current" '.[] | select(.workspace.id == $id) | .address')
set target_addrs (hyprctl clients -j | jq -r --argjson id "$target" '.[] | select(.workspace.id == $id) | .address')

# If both empty, nothing to do
if test (count $current_addrs) -eq 0 -a (count $target_addrs) -eq 0
    exit 0
end

# Build batch commands using a buffer workspace
set batch ""

# Move current windows -> buffer
for addr in $current_addrs
    set batch "$batch dispatch movetoworkspacesilent special:__swapbuf,address:$addr;"
end

# Move target windows -> current
for addr in $target_addrs
    set batch "$batch dispatch movetoworkspacesilent $current,address:$addr;"
end

# Move buffer -> target
for addr in $current_addrs
    set batch "$batch dispatch movetoworkspacesilent $target,address:$addr;"
end

# Execute batch
if test -n "$batch"
    hyprctl --batch "$batch" >/dev/null
end

# Follow the content to the target workspace
hyprctl dispatch workspace "$target" >/dev/null
