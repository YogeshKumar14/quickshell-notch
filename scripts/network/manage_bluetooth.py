#!/usr/bin/env python3
"""
manage_bluetooth.py — BlueZ D-Bus & bluetoothctl Controller Backend.

Fast BlueZ D-Bus snapshot (with bluetoothctl CLI fallback) for:
  status | list      Fast adapter & device snapshot (powered, discovering, battery, icon)
  scan               Active bounded discovery (~5s) to find nearby unpaired devices
  on | off           Toggle Bluetooth adapter power (unblocking rfkill if needed)
  toggle_conn <mac>  Connect or disconnect a device
  connect <mac>      Connect a device
  disconnect <mac>   Disconnect a device
  pair <mac>         Pair, trust, and connect a discovered device
  remove <mac>       Unpair / remove a device from adapter

JSON Output:
    {
        "ok": bool,
        "power": bool,
        "discovering": bool,
        "blocked": bool,
        "error": str,
        "devices": [
            {
                "mac": str, "name": str, "connected": bool, "paired": bool,
                "trusted": bool, "icon": str, "battery": int|null, "rssi": int|null
            }
        ]
    }
"""

import json
import os
import re
import shutil
import subprocess
import sys
import time

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "core"))
from process_utils import set_pdeathsig

TIMEOUT = 5
SCAN_SECONDS = 4.5
CONNECT_TIMEOUT = 15
MAC_REGEX = re.compile(r"^([0-9A-Fa-f]{2}[:-]){5}([0-9A-Fa-f]{2})$")
_MAC_LIKE_NAME = re.compile(r"^([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}$")

try:
    import dbus
    HAS_DBUS = True
except ImportError:
    dbus = None
    HAS_DBUS = False


def is_valid_mac(mac_str: str) -> bool:
    return bool(MAC_REGEX.match(mac_str.strip()))


def _rfkill_blocked() -> bool:
    rfkill_dir = "/sys/class/rfkill"
    try:
        entries = os.listdir(rfkill_dir)
    except OSError:
        entries = []
    if entries:
        for entry in entries:
            base = os.path.join(rfkill_dir, entry)
            try:
                with open(os.path.join(base, "type"), "r", encoding="utf-8") as f:
                    if f.read().strip() != "bluetooth":
                        continue
                with open(os.path.join(base, "soft"), "r", encoding="utf-8") as f:
                    soft = f.read().strip() == "1"
                with open(os.path.join(base, "hard"), "r", encoding="utf-8") as f:
                    hard = f.read().strip() == "1"
                if soft or hard:
                    return True
            except OSError:
                continue
        return False
    if not shutil.which("rfkill"):
        return False
    try:
        out = subprocess.check_output(["rfkill", "list", "bluetooth"], stderr=subprocess.DEVNULL, text=True, timeout=2)
        return "Soft blocked: yes" in out or "Hard blocked: yes" in out
    except Exception:
        return False


def _dbus_bus():
    if not HAS_DBUS:
        return None
    try:
        return dbus.SystemBus()
    except Exception:
        return None


def normalize_and_sort_devices(raw_devices: list[dict]) -> list[dict]:
    """Filter unnamed transient BLE beacons and sort: connected, paired, RSSI, name."""
    filtered = [
        d for d in raw_devices
        if d.get("paired") or d.get("connected") or not _MAC_LIKE_NAME.match(str(d.get("name", "")).strip())
    ]
    filtered.sort(
        key=lambda d: (
            not d.get("connected", False),
            not d.get("paired", False),
            -(d["rssi"] if d.get("rssi") is not None else -999),
            str(d.get("name", "")).lower(),
        )
    )
    return filtered


def _get_adapter_and_devices_dbus():
    bus = _dbus_bus()
    if bus is None:
        return None
    try:
        mgr = dbus.Interface(bus.get_object("org.bluez", "/"), "org.freedesktop.DBus.ObjectManager")
        objs = mgr.GetManagedObjects()
    except Exception:
        return None

    adapter_path = None
    adapter_props = {}
    for path, ifaces in sorted(objs.items()):
        if "org.bluez.Adapter1" in ifaces:
            adapter_path = str(path)
            adapter_props = dict(ifaces["org.bluez.Adapter1"])
            break

    if adapter_path is None:
        return {"adapter_path": None, "power": False, "discovering": False, "devices": []}

    is_on = bool(adapter_props.get("Powered", False))
    discovering = bool(adapter_props.get("Discovering", False))
    devices = []

    if is_on:
        prefix = adapter_path.rstrip("/") + "/dev_"
        for path, ifaces in objs.items():
            spath = str(path)
            if not spath.startswith(prefix) or "org.bluez.Device1" not in ifaces:
                continue
            dprops = ifaces["org.bluez.Device1"]
            mac = str(dprops.get("Address", ""))
            paired = bool(dprops.get("Paired", False))
            connected = bool(dprops.get("Connected", False))
            trusted = bool(dprops.get("Trusted", False))
            raw_name = str(dprops.get("Alias") or dprops.get("Name") or mac)
            rssi_val = int(dprops["RSSI"]) if "RSSI" in dprops else None
            icon = str(dprops.get("Icon", ""))
            batt_props = ifaces.get("org.bluez.Battery1")
            battery = int(batt_props["Percentage"]) if batt_props and "Percentage" in batt_props else None
            devices.append({
                "mac": mac,
                "name": raw_name,
                "connected": connected,
                "paired": paired,
                "trusted": trusted,
                "icon": icon,
                "battery": battery,
                "rssi": rssi_val,
                "_path": spath,
            })

    devices = normalize_and_sort_devices(devices)
    return {
        "adapter_path": adapter_path,
        "power": is_on,
        "discovering": discovering,
        "devices": devices,
    }


def _run_btctl(args: list[str], timeout: int = TIMEOUT, pdeath: bool = False) -> tuple[int, str, str]:
    try:
        res = subprocess.run(
            ["bluetoothctl", *args],
            capture_output=True,
            text=True,
            timeout=timeout,
            preexec_fn=set_pdeathsig if pdeath else None,
        )
        return res.returncode, res.stdout.strip(), res.stderr.strip()
    except subprocess.TimeoutExpired:
        return 124, "", "Bluetooth operation timed out"
    except FileNotFoundError:
        return 127, "", "bluetoothctl is not installed"
    except OSError as exc:
        return 1, "", str(exc)


def _get_status_cli() -> dict:
    code, show_out, err = _run_btctl(["show"], timeout=TIMEOUT)
    if code != 0:
        return {"power": False, "discovering": False, "devices": [], "error": err or "Bluetooth controller unavailable"}
    is_on = "Powered: yes" in show_out
    discovering = "Discovering: yes" in show_out
    devices = []
    if is_on:
        _, conn_out, _ = _run_btctl(["devices", "Connected"], timeout=TIMEOUT)
        connected_macs = {line.split()[1] for line in conn_out.splitlines() if line.startswith("Device ") and len(line.split()) >= 2}
        _, paired_out, _ = _run_btctl(["devices", "Paired"], timeout=TIMEOUT)
        paired_macs = {line.split()[1] for line in paired_out.splitlines() if line.startswith("Device ") and len(line.split()) >= 2}
        _, dev_out, _ = _run_btctl(["devices"], timeout=TIMEOUT)
        for line in dev_out.splitlines():
            parts = line.split(" ", 2)
            if len(parts) >= 3 and parts[0] == "Device":
                mac, name = parts[1], parts[2].strip()
                is_paired = mac in paired_macs
                is_conn = mac in connected_macs
                devices.append({
                    "mac": mac,
                    "name": name,
                    "connected": is_conn,
                    "paired": is_paired,
                    "trusted": False,
                    "icon": "",
                    "battery": None,
                    "rssi": None,
                })
        devices = normalize_and_sort_devices(devices)
    return {"power": is_on, "discovering": discovering, "devices": devices}


def get_status(ok: bool = True, error: str = "") -> dict:
    blocked = _rfkill_blocked()
    snap = _get_adapter_and_devices_dbus()
    if snap is None:
        cli = _get_status_cli()
        if not error and cli.get("error"):
            error = cli["error"]
            ok = False
        return {
            "ok": ok,
            "power": cli["power"],
            "discovering": cli["discovering"],
            "blocked": blocked,
            "error": error,
            "devices": cli["devices"][:20],
        }

    clean_devices = [{k: v for k, v in d.items() if k != "_path"} for d in snap["devices"][:20]]
    return {
        "ok": ok,
        "power": snap["power"],
        "discovering": snap["discovering"],
        "blocked": blocked,
        "error": error,
        "devices": clean_devices,
    }


def _find_device_path_dbus(mac: str) -> str | None:
    snap = _get_adapter_and_devices_dbus()
    if not snap:
        return None
    target = mac.strip().upper().replace("-", ":")
    for d in snap["devices"]:
        if d["mac"].upper() == target:
            return d["_path"]
    if snap["adapter_path"]:
        guess = f"{snap['adapter_path']}/dev_{target.replace(':', '_')}"
        return guess
    return None


def _clean_bt_error(msg: str) -> str:
    msg = (msg or "Bluetooth error").strip()
    if "br-connection-page-timeout" in msg or "Timed out" in msg or "Timeout" in msg:
        return "Device unreachable (page timeout)"
    if "br-connection-profile-unavailable" in msg:
        return "Audio/input profile unavailable on device"
    if "Authentication" in msg or "Rejected" in msg:
        return "Pairing rejected or PIN failed"
    if "NotReady" in msg:
        return "Bluetooth adapter is powered off"
    if "AlreadyConnected" in msg:
        return "Device is already connected"
    return msg.splitlines()[-1].replace("Failed to ", "")


def set_power(turn_on: bool) -> tuple[bool, str]:
    if turn_on and _rfkill_blocked() and shutil.which("rfkill"):
        subprocess.run(["rfkill", "unblock", "bluetooth"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=2)

    bus = _dbus_bus()
    snap = _get_adapter_and_devices_dbus()
    if bus and snap and snap["adapter_path"]:
        try:
            props = dbus.Interface(bus.get_object("org.bluez", snap["adapter_path"]), "org.freedesktop.DBus.Properties")
            props.Set("org.bluez.Adapter1", "Powered", dbus.Boolean(turn_on))
            return True, ""
        except Exception as exc:
            err = _clean_bt_error(str(exc))
            return False, err

    code, out, err = _run_btctl(["power", "on" if turn_on else "off"], timeout=TIMEOUT)
    if code == 0:
        return True, ""
    return False, _clean_bt_error(err or out)


def scan_devices() -> tuple[bool, str]:
    bus = _dbus_bus()
    snap = _get_adapter_and_devices_dbus()
    if bus and snap and snap["adapter_path"]:
        if not snap["power"]:
            return False, "Turn Bluetooth on to scan for devices"
        adapter = dbus.Interface(bus.get_object("org.bluez", snap["adapter_path"]), "org.bluez.Adapter1")
        started = False
        try:
            if not snap["discovering"]:
                adapter.StartDiscovery()
                started = True
            time.sleep(SCAN_SECONDS)
            return True, ""
        except Exception as exc:
            return False, _clean_bt_error(str(exc))
        finally:
            if started:
                try:
                    adapter.StopDiscovery()
                except Exception:
                    pass

    code, out, err = _run_btctl(["--timeout", "4", "scan", "on"], timeout=10, pdeath=True)
    if code in (0, 124):
        return True, ""
    return False, _clean_bt_error(err or out)


def device_action(action: str, mac: str) -> tuple[bool, str]:
    mac = mac.strip().upper().replace("-", ":")
    if not is_valid_mac(mac):
        return False, f"Invalid Bluetooth MAC address: {mac}"

    bus = _dbus_bus()
    dev_path = _find_device_path_dbus(mac) if bus else None
    if bus and dev_path:
        try:
            obj = bus.get_object("org.bluez", dev_path)
            dev = dbus.Interface(obj, "org.bluez.Device1")
            props = dbus.Interface(obj, "org.freedesktop.DBus.Properties")
            if action == "toggle_conn":
                is_conn = bool(props.Get("org.bluez.Device1", "Connected"))
                action = "disconnect" if is_conn else "connect"
            if action == "disconnect":
                dev.Disconnect(timeout=CONNECT_TIMEOUT)
                return True, ""
            if action == "connect":
                is_paired = bool(props.Get("org.bluez.Device1", "Paired"))
                if not is_paired:
                    dev.Pair(timeout=CONNECT_TIMEOUT)
                props.Set("org.bluez.Device1", "Trusted", dbus.Boolean(True))
                dev.Connect(timeout=CONNECT_TIMEOUT)
                return True, ""
            if action == "pair":
                if not bool(props.Get("org.bluez.Device1", "Paired")):
                    dev.Pair(timeout=CONNECT_TIMEOUT)
                props.Set("org.bluez.Device1", "Trusted", dbus.Boolean(True))
                dev.Connect(timeout=CONNECT_TIMEOUT)
                return True, ""
            if action == "trust":
                props.Set("org.bluez.Device1", "Trusted", dbus.Boolean(True))
                return True, ""
            if action == "remove":
                snap = _get_adapter_and_devices_dbus()
                if snap and snap["adapter_path"]:
                    adapter = dbus.Interface(bus.get_object("org.bluez", snap["adapter_path"]), "org.bluez.Adapter1")
                    adapter.RemoveDevice(dbus.ObjectPath(dev_path))
                return True, ""
        except Exception as exc:
            # Fall back to bluetoothctl only when device object wasn't on D-Bus yet
            msg = str(exc)
            if "UnknownObject" not in msg:
                return False, _clean_bt_error(msg)

    # CLI fallback
    if action == "toggle_conn":
        _, info, _ = _run_btctl(["info", mac], timeout=TIMEOUT)
        action = "disconnect" if "Connected: yes" in info else "connect"

    if action == "pair":
        c1, o1, e1 = _run_btctl(["pair", mac], timeout=CONNECT_TIMEOUT, pdeath=True)
        if c1 != 0 and "AlreadyExists" not in (o1 + e1):
            return False, _clean_bt_error(e1 or o1)
        _run_btctl(["trust", mac], timeout=TIMEOUT)
        c2, o2, e2 = _run_btctl(["connect", mac], timeout=CONNECT_TIMEOUT, pdeath=True)
        return (True, "") if c2 == 0 else (False, _clean_bt_error(e2 or o2))

    code, out, err = _run_btctl([action, mac], timeout=CONNECT_TIMEOUT, pdeath=True)
    if code == 0:
        return True, ""
    return False, _clean_bt_error(err or out)


def main() -> int:
    action = sys.argv[1] if len(sys.argv) > 1 else "list"

    if action in ("status", "list"):
        print(json.dumps(get_status()))
        return 0

    if action == "scan":
        ok, err = scan_devices()
        print(json.dumps(get_status(ok=ok, error=err)))
        return 0

    if action in ("on", "off"):
        ok, err = set_power(action == "on")
        print(json.dumps(get_status(ok=ok, error=err)))
        return 0

    if action in ("toggle_conn", "connect", "disconnect", "pair", "trust", "remove"):
        if len(sys.argv) < 3:
            print(json.dumps(get_status(ok=False, error=f"Missing MAC address for '{action}'")))
            return 0
        ok, err = device_action(action, sys.argv[2])
        print(json.dumps(get_status(ok=ok, error=err)))
        return 0

    print(json.dumps(get_status(ok=False, error=f"Unknown action: {action}")))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
