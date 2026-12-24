/**
 * LockScreen.qml — Native Wayland WlSessionLock + PAM Subsystem
 *
 * Hosts LockScreenView across every connected monitor when locked:
 *   - Primary monitor: full interactive lock UI (clock, status capsule, media pill, password pill, power actions)
 *   - Extra monitors: blurred active wallpaper + aurora vignette + fat stacked clock
 *   - Zero CPU/GPU cost while unlocked (WlSessionLockSurface & timers only exist while locked)
 *   - Native Quickshell.Services.Pam verification using /etc/pam.d/hyprlock
 *   - Smooth 320ms unblur + zoom unlock transition before releasing the session lock
 */

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Pam

Item {
    id: root

    // Shared Aurora palette from TopNotch
    property color colorDark: "#0A2A4A"
    property color colorMid: "#0A84FF"
    property color colorBright: "#64D2FF"

    // Live status bindings from TopNotch
    property string clockFormat: "HH:mm"
    property int batteryLevel: 100
    property string batteryStatus: "Discharging"
    property bool wifiPower: true
    property bool btPower: false
    property int notifCount: 0

    // Live media bindings from TopNotch
    property bool isPlaying: false
    property string trackTitle: ""
    property string trackArtist: ""
    property string trackArtUrl: ""
    property var visualizerBars: []
    property real audioEnergy: 0.0
    property real beatLevel: 0.0

    /** Exposed read-only lock state (mirrored to work around Quickshell 0.3.2 omitting lockStateChanged on unlock) */
    readonly property bool isLocked: root._sessionLocked
    /** True while lock fade-out, snapshot, or session lock is active (pauses bottom waveform) */
    readonly property bool isLockBusy: root.isLocked || root._lockingPending
    /** Wired from shell.qml so lock() waits for bottom waveform fade only when it is visible */
    property bool bottomGlowVisible: false

    /** Internal state shared across lock surfaces */
    property bool _sessionLocked: false
    property string _sharpWallpaper: ""
    property string _blurWallpaper: ""
    property string _snapshotPath: ""
    property int _snapSeq: 0
    property bool _lockingPending: false
    property string _pendingPassword: ""
    property string _passwordBuffer: ""
    property bool _authBusy: false
    property string _errorMessage: ""
    property bool _unlockTransitioning: false
    property bool _capsLockOn: false
    property var _primaryView: null

    // Pre-generate & cache tiny sharp/blurred lock JPEGs at startup (and purge any stale RAM snapshot)
    Component.onCompleted: {
        root._refreshWallpaper();
        snapCleanupProc.running = true;
    }

    // Watch current_wallpaper natively (0 CPU forks; regenerates tiny cache on wallpaper change)
    FileView {
        id: wallFileWatcher
        path: Quickshell.env("HOME") + "/.config/quickshell/current_wallpaper"
        watchChanges: true
        onFileChanged: root._refreshWallpaper()
    }

    // Bundle Fredoka variable font (rounded plump display for fat stacked clock)
    FontLoader {
        id: fredokaLoader
        source: Qt.resolvedUrl("../assets/fonts/Fredoka.ttf")
    }
    readonly property string displayFontFamily: (fredokaLoader.status === FontLoader.Ready && fredokaLoader.name !== "")
        ? fredokaLoader.name
        : "Fredoka"

    function lock() {
        if (sessionLock.locked || root._lockingPending) return;
        root._lockingPending = true;
        root._passwordBuffer = "";
        root._pendingPassword = "";
        root._errorMessage = "";
        root._authBusy = false;
        root._unlockTransitioning = false;
        // Let BottomAmbientGlow smoothly fade out before capturing snapshot & locking (0ms if already hidden)
        if (root.bottomGlowVisible) {
            preLockSnapTimer.restart();
        } else {
            root._beginLockSnapshot();
        }
    }

    function _beginLockSnapshot() {
        if (!root._lockingPending || sessionLock.locked) return;
        // Do NOT fork Python cache_lock_wallpaper.py here — cache is already warm from startup/wallpaper change!
        // Capture a fast (~62ms, ~115KB, 0600) RAM-only snapshot so WlSessionLockSurface crossfades cleanly.
        root._snapSeq += 1;
        var rtDir = Quickshell.env("XDG_RUNTIME_DIR") || "/tmp";
        var outPath = rtDir + "/qs_lock_snap_" + root._snapSeq + ".jpg";
        var primaryOut = (Quickshell.screens && Quickshell.screens.length > 0 && Quickshell.screens[0].name)
            ? Quickshell.screens[0].name
            : "";
        root._snapshotPath = "";
        snapProc.targetPath = outPath;
        snapProc.command = primaryOut !== ""
            ? ["bash", "-c", "umask 077 && rm -f \"${XDG_RUNTIME_DIR:-/tmp}\"/qs_lock_snap_*.jpg && grim -s 0.75 -t jpeg -q 78 -o \"$1\" \"$2\"", "sh", primaryOut, outPath]
            : ["bash", "-c", "umask 077 && rm -f \"${XDG_RUNTIME_DIR:-/tmp}\"/qs_lock_snap_*.jpg && grim -s 0.75 -t jpeg -q 78 \"$1\"", "sh", outPath];
        snapProc.running = false;
        snapProc.running = true;
        // Safety fallback: never stall locking if grim hangs or is unavailable
        snapFallbackTimer.restart();
    }

    function _engageSessionLock(withSnapPath) {
        if (!root._lockingPending || sessionLock.locked) return;
        snapFallbackTimer.stop();
        root._snapshotPath = withSnapPath || "";
        // Set _sessionLocked and sessionLock.locked BEFORE clearing _lockingPending
        // so isLockBusy (isLocked || _lockingPending) NEVER bounces true->false->true!
        // Mirror explicitly because Quickshell 0.3.2 omits lockStateChanged on unlock.
        root._sessionLocked = true;
        sessionLock.locked = true;
        root._sessionLocked = sessionLock.locked;
        root._lockingPending = false;
    }

    function _resetUnlockState() {
        unlockFinishTimer.stop();
        if (pam.active) pam.abort();
        root._sessionLocked = false;
        root._unlockTransitioning = false;
        root._authBusy = false;
        root._passwordBuffer = "";
        root._pendingPassword = "";
        root._errorMessage = "";
        root._primaryView = null;
        root._snapshotPath = "";
        // Quietly wipe RAM snapshot 1s later so unlock has ZERO CPU/process spike!
        // No need to call _refreshWallpaper() here — FileView watcher handles wallpaper changes.
        snapCleanupDelayTimer.restart();
    }

    function _finishUnlock() {
        sessionLock.locked = false;
        // Explicitly sync mirrored state because Quickshell 0.3.2 omits lockStateChanged on unlock
        // (leaving isLocked, isLockBusy / BottomAmbientGlow.suppressed, and capsPollProc stuck true).
        if (!sessionLock.locked) {
            root._resetUnlockState();
        } else {
            root._sessionLocked = sessionLock.locked;
        }
    }

    function _submitPassword(pw) {
        if (root._authBusy || !pw || pw.length === 0) return;
        root._authBusy = true;
        root._errorMessage = "";
        root._pendingPassword = pw;
        if (pam.active) pam.abort();
        var started = pam.start();
        if (!started) {
            root._authBusy = false;
            root._pendingPassword = "";
            root._passwordBuffer = "";
            if (root._primaryView) root._primaryView.triggerErrorShake("Auth unavailable");
        }
    }

    function _refreshWallpaper() {
        if (!wallQueryProc.running) wallQueryProc.running = true;
    }

    // Resolve & cache tiny sharp (~62KB) + pre-blurred (~11KB) lock screen JPEGs (zero 8K decode stall!)
    Process {
        id: wallQueryProc
        command: ["python3", Quickshell.shellDir + "/scripts/desktop/cache_lock_wallpaper.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var res = JSON.parse(this.text.trim());
                    if (res.sharp && res.sharp !== "") root._sharpWallpaper = res.sharp;
                    if (res.blur && res.blur !== "") root._blurWallpaper = res.blur;
                } catch (e) {
                    console.log("LockScreen wallpaper cache error:", e);
                }
            }
        }
    }

    // Poll hardware Caps Lock LED only while locked (250ms, zero idle cost)
    Timer {
        id: capsPollTimer
        interval: 250
        repeat: true
        running: root._sessionLocked && !root._unlockTransitioning
        onTriggered: {
            if (!sessionLock.locked) {
                root._resetUnlockState();
                return;
            }
            if (!capsPollProc.running) capsPollProc.running = true;
        }
    }
    Process {
        id: capsPollProc
        command: ["bash", "-c", "cat /sys/class/leds/*capslock/brightness 2>/dev/null | grep -q '^1$' && echo 1 || echo 0"]
        stdout: StdioCollector {
            onStreamFinished: {
                root._capsLockOn = (this.text.trim() === "1");
            }
        }
    }

    // Fast RAM-only live desktop snapshot before engaging WlSessionLock (0600, deleted on unlock)
    Process {
        id: snapProc
        property string targetPath: ""
        onExited: function(exitCode) {
            if (!root._lockingPending) return;
            root._engageSessionLock(exitCode === 0 ? snapProc.targetPath : "");
        }
    }

    // Brief wait so BottomAmbientGlow finishes its 180ms fade-out before snapshot capture
    Timer {
        id: preLockSnapTimer
        interval: 195
        repeat: false
        onTriggered: root._beginLockSnapshot()
    }

    Timer {
        id: snapFallbackTimer
        interval: 200
        repeat: false
        onTriggered: {
            if (root._lockingPending) root._engageSessionLock("");
        }
    }

    Timer {
        id: snapCleanupDelayTimer
        interval: 1000
        repeat: false
        onTriggered: {
            snapCleanupProc.running = false;
            snapCleanupProc.running = true;
        }
    }

    Process {
        id: snapCleanupProc
        command: ["bash", "-c", "rm -f \"${XDG_RUNTIME_DIR:-/tmp}\"/qs_lock_snap_*.jpg"]
    }

    // Power action executor (Sleep / Restart / Shutdown)
    Process {
        id: powerProc
    }

    // Native PAM context reusing system /etc/pam.d/hyprlock config
    PamContext {
        id: pam
        config: "hyprlock"

        onResponseRequiredChanged: {
            if (pam.responseRequired && root._pendingPassword !== "") {
                var pw = root._pendingPassword;
                root._pendingPassword = "";
                pam.respond(pw);
            }
        }

        onCompleted: function(result) {
            if (result === PamResult.Success) {
                root._authBusy = false;
                root._passwordBuffer = "";
                root._pendingPassword = "";
                root._errorMessage = "";
                root._unlockTransitioning = true;
                unlockFinishTimer.restart();
            } else {
                root._authBusy = false;
                root._pendingPassword = "";
                root._passwordBuffer = "";
                var msg = "Wrong password";
                if (result === PamResult.MaxTries) msg = "Too many attempts";
                else if (result === PamResult.Error) msg = "Authentication error";
                root._errorMessage = msg;
                if (root._primaryView) root._primaryView.triggerErrorShake(msg);
            }
        }

        onError: function(err) {
            root._authBusy = false;
            root._pendingPassword = "";
            root._passwordBuffer = "";
            var msg = "Auth error";
            if (err === PamError.StartFailed) msg = "PAM start failed";
            root._errorMessage = msg;
            if (root._primaryView) root._primaryView.triggerErrorShake(msg);
        }
    }

    // Match unlock fade curve (170ms) so live desktop resumes cleanly right as blur clears
    Timer {
        id: unlockFinishTimer
        interval: 175
        repeat: false
        onTriggered: root._finishUnlock()
    }

    // Wayland ext-session-lock-v1 lock host across all connected screens
    WlSessionLock {
        id: sessionLock
        locked: false

        onLockStateChanged: {
            if (!sessionLock.locked && root._sessionLocked) root._resetUnlockState();
            else root._sessionLocked = sessionLock.locked;
        }

        // Quickshell 0.3.2 omits lockStateChanged on unlock but does emit secureStateChanged(secure=false);
        // re-check on the next tick so external unlocks also clear _sessionLocked immediately.
        onSecureStateChanged: {
            if (!sessionLock.secure) {
                Qt.callLater(function() {
                    if (!sessionLock.locked && root._sessionLocked) root._resetUnlockState();
                });
            }
        }

        WlSessionLockSurface {
            id: lockSurface
            color: "#0A0C12"

            readonly property bool isPrimaryScreen: {
                var screens = Quickshell.screens;
                if (!screens || screens.length === 0) return true;
                return lockSurface.screen === screens[0];
            }

            LockScreenView {
                id: view
                anchors.fill: parent
                isPrimary: lockSurface.isPrimaryScreen
                snapshotPath: lockSurface.isPrimaryScreen ? root._snapshotPath : ""
                wallpaperPath: root._sharpWallpaper
                blurredWallpaperPath: root._blurWallpaper
                displayFontFamily: root.displayFontFamily
                clockFormat: root.clockFormat
                colorDark: root.colorDark
                colorMid: root.colorMid
                colorBright: root.colorBright
                batteryLevel: root.batteryLevel
                batteryStatus: root.batteryStatus
                wifiPower: root.wifiPower
                btPower: root.btPower
                notifCount: root.notifCount
                isPlaying: root.isPlaying
                trackTitle: root.trackTitle
                trackArtist: root.trackArtist
                trackArtUrl: root.trackArtUrl
                visualizerBars: root.visualizerBars
                audioEnergy: root.audioEnergy
                beatLevel: root.beatLevel
                authBusy: root._authBusy
                errorMessage: root._errorMessage
                passwordBuffer: root._passwordBuffer
                unlockTransitioning: root._unlockTransitioning
                capsLockOn: root._capsLockOn

                onSubmitPassword: function(pw) {
                    root._submitPassword(pw);
                }
                onPasswordEdited: function(pw) {
                    root._passwordBuffer = pw;
                    if (pw.length > 0 && root._errorMessage !== "") root._errorMessage = "";
                }
                onPowerActionRequested: function(cmd) {
                    powerProc.command = ["bash", "-c", cmd];
                    powerProc.running = true;
                }

                Component.onCompleted: {
                    if (lockSurface.isPrimaryScreen) {
                        root._primaryView = view;
                        view.forceActiveFocus();
                    }
                }
            }
        }
    }
}
