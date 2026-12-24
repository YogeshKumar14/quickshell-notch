#!/usr/bin/env python3
"""
get_device_levels.py — Hardware Audio, Brightness, and Battery State Poller.

Queries system hardware states in a single fast batch process:
  - Master Volume & Microphone Input levels (parallel wpctl invocations)
  - Screen Brightness percentage (direct sysfs fast path, brightnessctl fallback)
  - Battery capacity & charging status (direct sysfs fast path)

CLI Output:
    JSON object: {
        "volume": int, "volume_muted": bool,
        "mic": int, "mic_muted": bool,
        "brightness": int,
        "battery": int, "battery_status": str
    }
"""

import json
import os
import subprocess

CACHE_FILE = f"/dev/shm/quickshell_hwpaths_{os.getuid()}"


def _parse_wpctl(out):
    if not out:
        return None, False
    muted = "[MUTED]" in out
    parts = out.split()
    for p in parts:
        try:
            return int(round(float(p) * 100)), muted
        except ValueError:
            continue
    return None, muted


def _read_text(path):
    try:
        with open(path, "r") as fp:
            return fp.read().strip()
    except OSError:
        return None


def _resolve_sysfs_paths():
    if os.path.isfile(CACHE_FILE):
        raw = _read_text(CACHE_FILE)
        if raw and "|" in raw:
            bl, bat = raw.split("|", 1)
            if (not bl or os.path.isdir(bl)) and (not bat or os.path.isdir(bat)):
                return bl or None, bat or None

    bl_path = None
    bl_root = "/sys/class/backlight"
    if os.path.isdir(bl_root):
        try:
            entries = sorted(os.listdir(bl_root))
            if entries:
                bl_path = os.path.join(bl_root, entries[0])
        except OSError:
            pass

    bat_path = None
    ps_root = "/sys/class/power_supply"
    if os.path.isdir(ps_root):
        try:
            entries = sorted(os.listdir(ps_root))
            for name in entries:
                if name.startswith("BAT"):
                    bat_path = os.path.join(ps_root, name)
                    break
            if not bat_path:
                for name in entries:
                    cand = os.path.join(ps_root, name)
                    t = _read_text(os.path.join(cand, "type"))
                    if t and t.lower() == "battery":
                        bat_path = cand
                        break
        except OSError:
            pass

    try:
        with open(CACHE_FILE, "w") as fp:
            fp.write(f"{bl_path or ''}|{bat_path or ''}")
    except OSError:
        pass
    return bl_path, bat_path


def get_brightness(bl_path):
    if bl_path:
        cur = _read_text(os.path.join(bl_path, "brightness"))
        mx = _read_text(os.path.join(bl_path, "max_brightness"))
        if cur is not None and mx is not None:
            try:
                mx_f = float(mx)
                if mx_f > 0:
                    return max(0, min(100, int(round((float(cur) / mx_f) * 100))))
            except ValueError:
                pass
    try:
        out = subprocess.check_output(["brightnessctl", "-m"], text=True, stderr=subprocess.DEVNULL, timeout=3)
        for line in out.splitlines():
            parts = line.split(",")
            if len(parts) >= 4:
                return max(0, min(100, int(parts[3].rstrip("%"))))
    except Exception:
        pass
    return None


def get_battery(bat_path):
    if bat_path:
        cap = _read_text(os.path.join(bat_path, "capacity"))
        status = _read_text(os.path.join(bat_path, "status"))
        if cap is not None:
            try:
                return max(0, min(100, int(cap))), status or "Unknown"
            except ValueError:
                pass
    return None, "Unknown"


def main():
    # Launch both wpctl PipeWire queries concurrently so roundtrips overlap
    vol_proc = None
    mic_proc = None
    try:
        vol_proc = subprocess.Popen(
            ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"],
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True
        )
    except Exception:
        pass
    try:
        mic_proc = subprocess.Popen(
            ["wpctl", "get-volume", "@DEFAULT_AUDIO_SOURCE@"],
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True
        )
    except Exception:
        pass

    # Read sysfs backlight & battery while wpctl executes in background
    bl_path, bat_path = _resolve_sysfs_paths()
    capacity, status = get_battery(bat_path)
    brightness = get_brightness(bl_path)

    vol_out = ""
    mic_out = ""
    if vol_proc:
        try:
            vol_out, _ = vol_proc.communicate(timeout=4)
        except Exception:
            vol_proc.kill()
    if mic_proc:
        try:
            mic_out, _ = mic_proc.communicate(timeout=4)
        except Exception:
            mic_proc.kill()

    vol_level, vol_muted = _parse_wpctl(vol_out)
    mic_level, mic_muted = _parse_wpctl(mic_out)

    print(json.dumps({
        "volume": vol_level,
        "volume_muted": vol_muted,
        "mic": mic_level,
        "mic_muted": mic_muted,
        "brightness": brightness,
        "battery": capacity,
        "battery_status": status
    }), flush=True)


if __name__ == "__main__":
    main()
