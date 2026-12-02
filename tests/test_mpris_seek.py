#!/usr/bin/env python3
"""
tests/test_mpris_seek.py — Authentic D-Bus MPRIS Seek & Duration Test Suite.

Exercises scripts/notch/mpris_seek.py and scripts/notch/mpris_duration.py
against live temporary MPRIS D-Bus services with varied player capabilities
(seek_only, setpos_only, both, cannot_seek, non-ObjectPath track IDs).
"""

import os
import subprocess
import sys
from pathlib import Path

import pytest

try:
    import dbus
    import dbus.mainloop.glib  # noqa: F401
    HAS_DBUS = bool(os.environ.get("DBUS_SESSION_BUS_ADDRESS"))
    if HAS_DBUS:
        dbus.SessionBus()
except Exception:
    HAS_DBUS = False

pytestmark = pytest.mark.skipif(not HAS_DBUS, reason="Requires active D-Bus session bus")

BASE_DIR = Path(__file__).resolve().parent.parent
NOTCH_SCRIPTS = BASE_DIR / "scripts" / "notch"
SEEK_SCRIPT = str(NOTCH_SCRIPTS / "mpris_seek.py")
DURATION_SCRIPT = str(NOTCH_SCRIPTS / "mpris_duration.py")

_MOCK_PLAYER_SRC = """
import json
import sys
import dbus
import dbus.service
import dbus.mainloop.glib
from gi.repository import GLib

service_name = sys.argv[1]
init_pos = int(sys.argv[2])
mode = sys.argv[3]
track_id = sys.argv[4]

dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()
bus_name = dbus.service.BusName(f"org.mpris.MediaPlayer2.{service_name}", bus)


class MockPlayer(dbus.service.Object):
    def __init__(self):
        super().__init__(bus, "/org/mpris/MediaPlayer2")
        self.position = init_pos
        self.seek_calls = []
        self.setpos_calls = []

    @dbus.service.method("org.mpris.MediaPlayer2.Player", in_signature="x", out_signature="")
    def Seek(self, offset):
        if mode == "setpos_only":
            raise dbus.exceptions.DBusException("org.freedesktop.DBus.Error.NotSupported", "Seek disabled")
        self.seek_calls.append(int(offset))
        self.position = max(0, min(300_000_000, self.position + int(offset)))

    @dbus.service.method("org.mpris.MediaPlayer2.Player", in_signature="ox", out_signature="")
    def SetPosition(self, tid, pos):
        if mode == "seek_only":
            raise dbus.exceptions.DBusException("org.freedesktop.DBus.Error.NotSupported", "SetPosition disabled")
        self.setpos_calls.append((str(tid), int(pos)))
        self.position = max(0, min(300_000_000, int(pos)))

    @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="ss", out_signature="v")
    def Get(self, interface, prop):
        if prop == "CanSeek":
            return dbus.Boolean(mode != "cannot_seek")
        if prop == "Position":
            return dbus.Int64(self.position)
        if prop == "PlaybackStatus":
            return dbus.String("Playing")
        if prop == "Metadata":
            tid_val = dbus.ObjectPath(track_id) if track_id.startswith("/") else dbus.String(track_id)
            return dbus.Dictionary({
                "xesam:title": dbus.String("Seek Test Track"),
                "mpris:length": dbus.Int64(300_000_000),
                "mpris:trackid": tid_val,
            }, signature="sv")
        return ""

    @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface):
        return {
            "CanSeek": dbus.Boolean(mode != "cannot_seek"),
            "Position": dbus.Int64(self.position),
            "PlaybackStatus": dbus.String("Playing"),
            "Metadata": self.Get(interface, "Metadata"),
        }

    @dbus.service.method("org.test.MockControl", in_signature="", out_signature="s")
    def GetState(self):
        return json.dumps({
            "position": self.position,
            "seek_calls": self.seek_calls,
            "setpos_calls": self.setpos_calls,
        })


player = MockPlayer()
print("READY", flush=True)
GLib.MainLoop().run()
"""


class MockMprisPlayer:
    def __init__(self, service_name, init_pos=50_000_000, mode="both", track_id="/org/mpris/MediaPlayer2/TrackList/1"):
        self.service_name = service_name
        self.init_pos = init_pos
        self.mode = mode
        self.track_id = track_id
        self.proc = None
        self.ctrl = None

    def __enter__(self):
        self.proc = subprocess.Popen(
            [sys.executable, "-c", _MOCK_PLAYER_SRC, self.service_name, str(self.init_pos), self.mode, self.track_id],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )
        line = self.proc.stdout.readline().strip()
        assert line == "READY", f"MockMprisPlayer failed to start: {line} {self.proc.stderr.read()}"
        dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
        bus = dbus.SessionBus()
        obj = bus.get_object(f"org.mpris.MediaPlayer2.{self.service_name}", "/org/mpris/MediaPlayer2")
        self.ctrl = dbus.Interface(obj, "org.test.MockControl")
        return self

    def __exit__(self, exc_type, exc_val, exc_tb):
        if self.proc:
            self.proc.terminate()
            try:
                self.proc.wait(timeout=1.5)
            except subprocess.TimeoutExpired:
                self.proc.kill()

    def state(self):
        import json
        return json.loads(str(self.ctrl.GetState()))


def _run_seek(*args):
    return subprocess.run([sys.executable, SEEK_SCRIPT, *args], capture_output=True, text=True, check=False)


def _run_dur(*args):
    return subprocess.run([sys.executable, DURATION_SCRIPT, *args], capture_output=True, text=True, check=False)


def test_relative_seek_on_seek_only_player():
    with MockMprisPlayer("SeekOnlyPlayer", mode="seek_only") as p:
        res = _run_seek("-10", "--relative", "-p", "SeekOnlyPlayer", "--current-pos", "50")
        assert res.returncode == 0, res.stderr
        st = p.state()
        assert st["seek_calls"] == [-10_000_000]
        assert st["position"] == 40_000_000


def test_relative_seek_fallback_on_setpos_only_player():
    with MockMprisPlayer("SetPosOnlyPlayer", mode="setpos_only") as p:
        res = _run_seek("-10", "--relative", "-p", "SetPosOnlyPlayer", "--current-pos", "50")
        assert res.returncode == 0, res.stderr
        st = p.state()
        assert len(st["setpos_calls"]) == 1
        assert st["setpos_calls"][0][1] == 40_000_000
        assert st["position"] == 40_000_000


def test_absolute_seek_on_setpos_only_player():
    with MockMprisPlayer("SetPosOnlyPlayer", mode="setpos_only") as p:
        res = _run_seek("25.5", "--absolute", "-p", "SetPosOnlyPlayer")
        assert res.returncode == 0, res.stderr
        st = p.state()
        assert len(st["setpos_calls"]) == 1
        assert st["setpos_calls"][0][1] == 25_500_000
        assert st["position"] == 25_500_000


def test_absolute_seek_fallback_on_seek_only_player():
    with MockMprisPlayer("SeekOnlyPlayer", mode="seek_only") as p:
        res = _run_seek("25.5", "--absolute", "-p", "SeekOnlyPlayer", "--current-pos", "50")
        assert res.returncode == 0, res.stderr
        st = p.state()
        assert st["seek_calls"] == [-24_500_000]
        assert st["position"] == 25_500_000


def test_non_objectpath_track_id_handled():
    with MockMprisPlayer("SpotifyLikePlayer", mode="setpos_only", track_id="spotify:track:4cOdK2wGLETKBW3PvgPWqT"):
        res = _run_seek("-10", "--relative", "-p", "SpotifyLikePlayer", "--current-pos", "50")
        assert res.returncode == 0, res.stderr


def test_relative_seek_clamps_at_zero():
    with MockMprisPlayer("BoundaryPlayer", mode="both") as p:
        res = _run_seek("-100", "--relative", "-p", "BoundaryPlayer", "--current-pos", "50")
        assert res.returncode == 0, res.stderr
        assert p.state()["position"] == 0


def test_target_substring_matching():
    with MockMprisPlayer("complex_player_instance_99", mode="both") as p:
        res = _run_seek("-10", "--relative", "-p", "complex_player", "--current-pos", "50")
        assert res.returncode == 0, res.stderr
        assert len(p.state()["seek_calls"]) == 1


def test_concurrent_players_targeted_seek():
    with MockMprisPlayer("firefox_test_seek", mode="both", init_pos=100_000_000) as firefox:
        with MockMprisPlayer("spotify_test_seek", mode="both", init_pos=50_000_000) as spotify:
            res = _run_seek("-10", "--relative", "-p", "spotify_test_seek", "--current-pos", "50")
            assert res.returncode == 0, res.stderr
            assert len(spotify.state()["seek_calls"]) == 1
            assert len(firefox.state()["seek_calls"]) == 0


def test_accumulated_delta_single_atomic_seek():
    with MockMprisPlayer("RapidClickPlayer", mode="both", init_pos=60_000_000) as p:
        res = _run_seek("-30", "--relative", "-p", "RapidClickPlayer", "--current-pos", "60")
        assert res.returncode == 0, res.stderr
        st = p.state()
        assert st["seek_calls"] == [-30_000_000]
        assert st["position"] == 30_000_000


def test_mpris_duration_resolution():
    with MockMprisPlayer("DurationPlayer", mode="both"):
        res = _run_dur("-p", "DurationPlayer")
        assert res.returncode == 0, res.stderr
        assert abs(float(res.stdout.strip()) - 300.0) < 0.1


def test_mpris_duration_nonexistent_player_fallback():
    res = _run_dur("-p", "NonExistentDummyPlayerXYZ")
    assert res.returncode == 0, res.stderr
    assert float(res.stdout.strip()) == 0.0


def test_mpris_duration_case_insensitive_and_reverse_dns():
    with MockMprisPlayer("DurationPlayer", mode="both"):
        res1 = _run_dur("-p", "durationplayer")
        assert res1.returncode == 0
        assert abs(float(res1.stdout.strip()) - 300.0) < 0.1

        res2 = _run_dur("-p", "org.mpris.MediaPlayer2.io.github.DurationPlayer")
        assert res2.returncode == 0
        assert abs(float(res2.stdout.strip()) - 300.0) < 0.1


def test_can_seek_false_rejects_seek():
    with MockMprisPlayer("NoSeekPlayer", mode="cannot_seek") as p:
        _run_seek("-10", "--relative", "-p", "NoSeekPlayer", "--current-pos", "50")
        st = p.state()
        assert st["seek_calls"] == []
        assert st["setpos_calls"] == []
