#!/usr/bin/env bash

# Non-blocking, single-instance wallpaper application with PID lockfile
TARGET_PIC="$1"

if [ -z "$TARGET_PIC" ] || [ ! -f "$TARGET_PIC" ]; then
    echo "Usage: apply_wallpaper.sh /path/to/image" >&2
    exit 1
fi

# Non-blocking lock: if another apply_wallpaper instance is running, exit cleanly
LOCK_FILE="${XDG_RUNTIME_DIR:-/tmp}/quickshell_wallpaper_${UID:-0}.lock"
exec 200>"$LOCK_FILE"
flock -n 200 || exit 0

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Auto-bootstrap Matugen configuration and templates if missing
if [ ! -f "$HOME/.config/matugen/config.toml" ] && [ -d "$SCRIPT_DIR/../../templates/matugen" ]; then
    mkdir -p "$HOME/.config/matugen"
    cp -r "$SCRIPT_DIR/../../templates/matugen/"* "$HOME/.config/matugen/" 2>/dev/null || true
fi

# 1. Run color palette generator FIRST (Matugen preferred: zero cache, fast CAM16; fallback to Wallust)
if command -v matugen >/dev/null 2>&1 && matugen image "$TARGET_PIC" -m dark --source-color-index 0 >/dev/null 2>&1; then
    :
elif command -v wallust >/dev/null 2>&1; then
    wallust run -n -b thumb "$TARGET_PIC" >/dev/null 2>&1 || true
fi

# 2. Emit PALETTE_READY so listeners (like QuickShell) immediately update accent colors
echo "PALETTE_READY"

# 3. Read transition duration and type from permanent config
SETTINGS_FILE="$HOME/.config/quickshell/notch_settings.json"
DURATION=0.5
TYPE="outer"

if [ -f "$SETTINGS_FILE" ]; then
    PARSED=$(python3 -c "
import json, sys
d = json.load(open(sys.argv[1]))
print(f\"{d.get('wall_duration', 0.5)} {d.get('wall_type', 'outer') or 'outer'}\")
" "$SETTINGS_FILE" 2>/dev/null)
    if [ -n "$PARSED" ]; then
        read -r DURATION TYPE <<< "$PARSED"
    fi
fi
DURATION="${DURATION:-0.5}"
TYPE="${TYPE:-outer}"

# 4. Ensure awww-daemon is running (wait for it to be ready)
if ! awww query >/dev/null 2>&1; then
    awww-daemon --format xrgb &
    for _ in $(seq 1 50); do
        awww query >/dev/null 2>&1 && break
        sleep 0.1
    done
fi

# 5. Get focused monitor
FOCUSED_MONITOR=$(hyprctl monitors 2>/dev/null | awk '/^Monitor/{name=$2} /focused: yes/{print name}')

# 6. Apply wallpaper (transition starts ONLY AFTER palette is generated)
if [ "$TYPE" = "none" ]; then
    if [ -n "$FOCUSED_MONITOR" ]; then
        awww img -o "$FOCUSED_MONITOR" "$TARGET_PIC" --transition-type none
    else
        awww img "$TARGET_PIC" --transition-type none
    fi
else
    if [ -n "$FOCUSED_MONITOR" ]; then
        awww img -o "$FOCUSED_MONITOR" "$TARGET_PIC" --transition-fps 60 --transition-type "$TYPE" --transition-step 90 --transition-duration "$DURATION"
    else
        awww img "$TARGET_PIC" --transition-fps 60 --transition-type "$TYPE" --transition-step 90 --transition-duration "$DURATION"
    fi
fi
APPLY_STATUS=$?

if [ "$APPLY_STATUS" -ne 0 ]; then
    echo "awww img failed (exit $APPLY_STATUS); wallpaper not applied" >&2
    exit 1
fi

# 7. Save current wallpaper path (atomically)
mkdir -p "$HOME/.config/quickshell"
CURRENT_FILE="$HOME/.config/quickshell/current_wallpaper"
TMP_FILE="$CURRENT_FILE.tmp"
echo "$TARGET_PIC" > "$TMP_FILE"
mv "$TMP_FILE" "$CURRENT_FILE"

# 8. Pre-generate tiny sharp + blurred lock screen JPEGs in the background (0ms lock freeze)
LOCK_CACHE_SCRIPT="$HOME/.config/quickshell/scripts/desktop/cache_lock_wallpaper.py"
if [ -f "$LOCK_CACHE_SCRIPT" ]; then
    python3 "$LOCK_CACHE_SCRIPT" "$TARGET_PIC" >/dev/null 2>&1 &
fi
