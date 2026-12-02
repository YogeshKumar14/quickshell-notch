#!/usr/bin/env python3
"""
manage_wifi.py — NetworkManager nmcli Wi-Fi Backend & Connection Controller.

Actions:
    status                    Fast radio state & active SSID check (no scan)
    list                      Cached Wi-Fi list (--rescan no) + saved state
    rescan                    Active hardware Wi-Fi rescan (--rescan yes)
    on | off                  Enable or disable Wi-Fi hardware radio
    connect <ssid> [password] Connect to saved or new Wi-Fi network
    disconnect                Disconnect current active Wi-Fi connection
    forget <ssid>             Delete saved NetworkManager profile for SSID

JSON Output:
    {
        "ok": bool,
        "power": bool,
        "active": str,
        "active_signal": int,
        "needs_auth": bool,
        "error": str,
        "networks": [
            {"ssid": str, "signal": int, "security": str, "active": bool, "saved": bool}
        ]
    }
"""

import json
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "core"))
from process_utils import set_pdeathsig

TIMEOUT = 5
SCAN_TIMEOUT = 15
CONNECT_TIMEOUT = 30


def _split_nmcli(line: str) -> list[str]:
    return [p.replace(r"\:", ":") for p in re.split(r"(?<!\\):", line)]


def _run_nmcli(args: list[str], timeout: int = TIMEOUT, pdeath: bool = False) -> tuple[int, str, str]:
    try:
        res = subprocess.run(
            ["nmcli", *args],
            capture_output=True,
            text=True,
            timeout=timeout,
            preexec_fn=set_pdeathsig if pdeath else None,
        )
        return res.returncode, res.stdout.strip(), res.stderr.strip()
    except subprocess.TimeoutExpired:
        return 124, "", "Operation timed out"
    except FileNotFoundError:
        return 127, "", "nmcli is not installed"
    except OSError as exc:
        return 1, "", str(exc)


def _radio_enabled() -> bool:
    code, out, _ = _run_nmcli(["radio", "wifi"], timeout=TIMEOUT)
    return code == 0 and out.strip() == "enabled"


def _saved_and_active_profiles() -> tuple[str, set[str]]:
    active_ssid = ""
    saved_ssids: set[str] = set()
    code, out, _ = _run_nmcli(["-t", "-f", "name,type,active", "connection", "show"], timeout=TIMEOUT)
    if code == 0:
        for line in out.splitlines():
            parts = _split_nmcli(line)
            if len(parts) >= 3 and "wireless" in parts[1]:
                saved_ssids.add(parts[0])
                if parts[2] == "yes":
                    active_ssid = parts[0]
    return active_ssid, saved_ssids


def _wifi_device() -> str:
    code, out, _ = _run_nmcli(["-t", "-f", "DEVICE,TYPE,STATE", "dev", "status"], timeout=TIMEOUT)
    if code == 0:
        for line in out.splitlines():
            parts = _split_nmcli(line)
            if len(parts) >= 3 and parts[1] == "wifi":
                return parts[0]
    return ""


def get_status_fast() -> dict:
    """Return power and active SSID without listing/scanning networks."""
    is_on = _radio_enabled()
    active_ssid = ""
    if is_on:
        active_ssid, _ = _saved_and_active_profiles()
    return {
        "ok": True,
        "power": is_on,
        "active": active_ssid,
        "active_signal": 0,
        "needs_auth": False,
        "error": "",
        "networks": [],
    }


def parse_wifi_list(raw_output: str, active_ssid: str, saved_ssids: set[str]) -> tuple[list[dict], int]:
    """Parse `nmcli -t -f ssid,signal,security,active dev wifi list`, keeping strongest AP per SSID."""
    by_ssid: dict[str, dict] = {}
    for line in raw_output.splitlines():
        parts = _split_nmcli(line)
        if len(parts) < 4:
            continue
        ssid, sig_str, security, active_flag = parts[0], parts[1], parts[2], parts[3]
        if not ssid:
            continue
        try:
            sig = max(0, min(100, int(sig_str)))
        except ValueError:
            sig = 0
        sec = "" if security in ("--", "") else security
        is_active = (active_flag == "yes") or (ssid == active_ssid and bool(active_ssid))
        existing = by_ssid.get(ssid)
        if existing is None:
            by_ssid[ssid] = {
                "ssid": ssid,
                "signal": sig,
                "security": sec,
                "active": is_active,
                "saved": ssid in saved_ssids,
            }
        else:
            # Prefer strongest signal while preserving active state if any BSSID for this SSID is active
            if is_active:
                existing["active"] = True
            if sig > existing["signal"] or (is_active and not existing.get("_active_sig")):
                existing["signal"] = sig
                existing["security"] = sec or existing["security"]
                if is_active:
                    existing["_active_sig"] = True

    networks = []
    active_sig = 0
    for net in by_ssid.values():
        net.pop("_active_sig", None)
        if net["active"]:
            active_sig = max(active_sig, net["signal"])
        networks.append(net)

    networks.sort(key=lambda x: (not x["active"], not x["saved"], -x["signal"], x["ssid"].lower()))
    return networks[:15], active_sig


def get_status(rescan: bool = False, ok: bool = True, error: str = "", needs_auth: bool = False) -> dict:
    is_on = _radio_enabled()
    active_ssid = ""
    networks: list[dict] = []
    active_sig = 0

    if is_on:
        active_ssid, saved_ssids = _saved_and_active_profiles()
        rescan_flag = "yes" if rescan else "no"
        code, list_out, list_err = _run_nmcli(
            ["-t", "-f", "ssid,signal,security,active", "dev", "wifi", "list", "--rescan", rescan_flag],
            timeout=SCAN_TIMEOUT if rescan else TIMEOUT,
        )
        if code == 0:
            networks, active_sig = parse_wifi_list(list_out, active_ssid, saved_ssids)
            if not active_ssid:
                for net in networks:
                    if net["active"]:
                        active_ssid = net["ssid"]
                        break
        elif ok and not error:
            error = list_err or "Failed to scan Wi-Fi networks"

    return {
        "ok": ok,
        "power": is_on,
        "active": active_ssid,
        "active_signal": active_sig,
        "needs_auth": needs_auth,
        "error": error,
        "networks": networks,
    }


def _clean_nmcli_error(err: str, out: str) -> tuple[str, bool]:
    msg = (err or out or "Wi-Fi command failed").strip()
    lower = msg.lower()
    needs_auth = any(
        tok in lower
        for tok in ("secrets were required", "password", "802-11-wireless-security", "no network with ssid", "not authorized")
    )
    if msg.startswith("Error: "):
        msg = msg[len("Error: "):]
    return msg.splitlines()[0], needs_auth


def connect_network(ssid: str, password: str | None) -> tuple[bool, str, bool]:
    ssid = ssid.strip()
    if not ssid:
        return False, "Network SSID cannot be empty", False

    _, saved_ssids = _saved_and_active_profiles()
    if password:
        # Remove stale saved profile with same name if present so new password isn't ignored by NM
        if ssid in saved_ssids:
            _run_nmcli(["connection", "delete", "id", ssid], timeout=TIMEOUT)
        code, out, err = _run_nmcli(
            ["dev", "wifi", "connect", ssid, "password", password],
            timeout=CONNECT_TIMEOUT,
            pdeath=True,
        )
    elif ssid in saved_ssids:
        code, out, err = _run_nmcli(["connection", "up", "id", ssid], timeout=CONNECT_TIMEOUT, pdeath=True)
    else:
        code, out, err = _run_nmcli(["dev", "wifi", "connect", ssid], timeout=CONNECT_TIMEOUT, pdeath=True)

    if code == 0:
        return True, "", False
    clean_err, needs_auth = _clean_nmcli_error(err, out)
    # If activating a saved profile failed due to missing/invalid secrets, prompt user for password
    if not password and ssid in saved_ssids and needs_auth:
        return False, "Authentication failed — enter password to reconnect", True
    return False, clean_err, needs_auth


def main() -> int:
    action = sys.argv[1] if len(sys.argv) > 1 else "list"

    if action == "status":
        print(json.dumps(get_status_fast()))
        return 0

    if action == "list":
        print(json.dumps(get_status(rescan=False)))
        return 0

    if action == "rescan":
        print(json.dumps(get_status(rescan=True)))
        return 0

    ok = True
    error = ""
    needs_auth = False

    if action == "on":
        code, out, err = _run_nmcli(["radio", "wifi", "on"], timeout=TIMEOUT)
        if code != 0:
            ok = False
            error, _ = _clean_nmcli_error(err, out)
        print(json.dumps(get_status(rescan=False, ok=ok, error=error)))
        return 0

    if action == "off":
        code, out, err = _run_nmcli(["radio", "wifi", "off"], timeout=TIMEOUT)
        if code != 0:
            ok = False
            error, _ = _clean_nmcli_error(err, out)
        print(json.dumps(get_status(rescan=False, ok=ok, error=error)))
        return 0

    if action == "connect":
        if len(sys.argv) < 3 or not sys.argv[2].strip():
            payload = get_status(rescan=False, ok=False, error="Missing SSID")
            print(json.dumps(payload))
            return 0
        ssid = sys.argv[2]
        password = sys.argv[3] if len(sys.argv) > 3 and sys.argv[3] != "" else None
        ok, error, needs_auth = connect_network(ssid, password)
        print(json.dumps(get_status(rescan=False, ok=ok, error=error, needs_auth=needs_auth)))
        return 0

    if action == "disconnect":
        dev = _wifi_device()
        if dev:
            code, out, err = _run_nmcli(["dev", "disconnect", dev], timeout=TIMEOUT)
            if code != 0:
                ok = False
                error, _ = _clean_nmcli_error(err, out)
        else:
            active_ssid, _ = _saved_and_active_profiles()
            if active_ssid:
                code, out, err = _run_nmcli(["connection", "down", "id", active_ssid], timeout=TIMEOUT)
                if code != 0:
                    ok = False
                    error, _ = _clean_nmcli_error(err, out)
        print(json.dumps(get_status(rescan=False, ok=ok, error=error)))
        return 0

    if action == "forget":
        if len(sys.argv) < 3 or not sys.argv[2].strip():
            print(json.dumps(get_status(rescan=False, ok=False, error="Missing SSID to forget")))
            return 0
        ssid = sys.argv[2].strip()
        code, out, err = _run_nmcli(["connection", "delete", "id", ssid], timeout=TIMEOUT)
        if code != 0:
            ok = False
            error, _ = _clean_nmcli_error(err, out)
        print(json.dumps(get_status(rescan=False, ok=ok, error=error)))
        return 0

    print(json.dumps(get_status(rescan=False, ok=False, error=f"Unknown action: {action}")))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
