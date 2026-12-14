#!/bin/bash
# Run a map headless for a few frames and print script errors.   tools/test_map.sh <map id> [frames]
# needs GODOT=/path/to/godot (4.3). Writes the map id into user://save.cfg like the lobby picker does.
G=${GODOT:-godot}; ID=${1:-meadow}; N=${2:-120}
D=$(dirname "$0")/../godot
CFG=$HOME/.local/share/godot/app_userdata/ROXSLOB; mkdir -p "$CFG"
printf '[main]\nsolo_map="%s"\n' "$ID" > "$CFG/save.cfg"
timeout 240 "$G" --headless --path "$D" --quit-after "$N" res://scenes/solo.tscn 2>&1 | grep -E "ERROR|SCRIPT ERROR|Parse Error|WARNING: .*GDScript" | grep -v 'Parameter "m" is null' | head -20
echo "[test_map $ID done]"
