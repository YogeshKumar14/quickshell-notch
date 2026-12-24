/**
 * shell.qml — QuickShell Entry Point & Wayland LayerShell Surface Host
 *
 * Configures the top-level Wayland desktop integration:
 *   - NotificationServer daemon capturing desktop notifications into a persistent ListModel
 *   - PanelWindow anchored to Top with dynamic width/height driven by TopNotch.qml
 *   - LayerShell region masking to allow input passthrough outside the notch pill
 *   - Unix domain socket server (/tmp/quickshell-notch.sock) for external IPC commands
 *   - Lazy loader for the standalone SettingsWindow dialog
 */

import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications
import QtQuick
import "components"
import "theme"

Scope {
    id: root

    // === Apple macOS San Francisco (SF Pro) & SF Mono Fallback Loaders ===
    // Only instantiate FontLoaders if SF Pro isn't already installed system-wide (saves ~24 MB RAM)
    Loader {
        id: fontFallbackLoader
        active: Qt.fontFamilies().indexOf("SF Pro") === -1
        sourceComponent: Item {
            FontLoader { source: Qt.resolvedUrl("assets/fonts/SF-Pro.ttf") }
            FontLoader { source: Qt.resolvedUrl("assets/fonts/SF-Pro-Display-Regular.otf") }
            FontLoader { source: Qt.resolvedUrl("assets/fonts/SF-Pro-Display-Medium.otf") }
            FontLoader { source: Qt.resolvedUrl("assets/fonts/SF-Pro-Display-Semibold.otf") }
            FontLoader { source: Qt.resolvedUrl("assets/fonts/SF-Pro-Display-Bold.otf") }
            FontLoader { source: Qt.resolvedUrl("assets/fonts/SFMono-Regular.otf") }
            FontLoader { source: Qt.resolvedUrl("assets/fonts/SFMono-Medium.otf") }
            FontLoader { source: Qt.resolvedUrl("assets/fonts/SFMono-Semibold.otf") }
            FontLoader { source: Qt.resolvedUrl("assets/fonts/SFMono-Bold.otf") }
        }
    }

    // Global Notification Engine
    ListModel {
        id: notifHistoryModel
    }
    
    NotificationServer {
        id: notifServer
        actionsSupported: true
        bodyMarkupSupported: true
        imageSupported: true
        
        onNotification: notif => {
            // Push to History
            notifHistoryModel.insert(0, {
                summary: notif.summary,
                body: notif.body,
                appName: notif.appName,
                appIcon: notif.appIcon,
                image: notif.image,
                urgency: notif.urgency,
                timestamp: Qt.formatTime(new Date(), "h:mm AP")
            });
            while (notifHistoryModel.count > 100) {
                notifHistoryModel.remove(notifHistoryModel.count - 1);
            }
            
            // Push to transient Notch Stack (opens the notch)
            notchComp.handleNewNotification();
        }
    }
    
    // Top Notch PanelWindow: 688x420 transparent window (allows 32px padding for inverted ears)
    PanelWindow {
        id: notchWindow

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.exclusiveZone: 0
        WlrLayershell.keyboardFocus: notchComp.grabsFocus ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        anchors {
            top: true
        }

        implicitWidth: Style.notchWidthExpanded + 128
        implicitHeight: Math.max(340, Style.notchHeightExpanded, notchComp.maxPageNotchHeight, notchComp.notifStackHeight) + 64
        color: "transparent"

        // Input passthrough: only the visible notchBox receives input, transparent area clicks through
        mask: Region { item: notchComp.notchBoxItem }

        TopNotch {
            id: notchComp
            anchors.fill: parent
            notifModel: notifHistoryModel
            onOpenFullSettings: {
                settingsUnloadTimer.stop();
                if (!settingsLoader.active) {
                    settingsLoader.active = true;
                } else if (settingsLoader.item) {
                    settingsLoader.item.toggle();
                }
            }
        }
    }

    // Full-width mirrored ambient glow visualizer on bottom layer (100% click-through, reuses CAVA stream)
    BottomAmbientGlow {
        id: bottomGlowWindow
        glowEnabled: notchComp.bottomGlowEnabledVal
        glowHeight: notchComp.bottomGlowHeightVal
        glowOpacity: notchComp.bottomGlowOpacityVal
        glowSensitivity: notchComp.bottomGlowSensitivityVal
        glow60Fps: notchComp.bottomGlow60FpsVal
        suppressed: lockScreen.isLockBusy
        isAudioActive: notchComp.isAudioActive
        visualizerBars: notchComp.visualizerBars
        audioEnergy: notchComp.auroraAudioLevel
        beatLevel: notchComp.auroraBeatLevel
        colorDark: notchComp.auroraColorDark
        colorMid: notchComp.auroraColorMid
        colorBright: notchComp.auroraColorBright
    }

    // Native Wayland Lock Screen (WlSessionLock + PAM, zero cost while unlocked)
    LockScreen {
        id: lockScreen
        bottomGlowVisible: bottomGlowWindow.visible
        colorDark: notchComp.auroraColorDark
        colorMid: notchComp.auroraColorMid
        colorBright: notchComp.auroraColorBright
        clockFormat: notchComp.clockFormatVal
        batteryLevel: notchComp.batteryLevel
        batteryStatus: notchComp.batteryStatus
        wifiPower: notchComp.wifiPower
        btPower: notchComp.btPower
        notifCount: notchComp.notifCount
        isPlaying: notchComp.isPlaying
        trackTitle: notchComp.trackTitle
        trackArtist: notchComp.trackArtist
        trackArtUrl: (notchComp.activePlayer && notchComp.activePlayer.trackArtUrl) ? notchComp.activePlayer.trackArtUrl : ""
        visualizerBars: notchComp.visualizerBars
        audioEnergy: notchComp.auroraAudioLevel
        beatLevel: notchComp.auroraBeatLevel
    }

    HyprlandFocusGrab {
        id: focusGrab
        active: notchComp.grabsFocus
        windows: [notchWindow]
    }

    // IPC Socket Server: keybinds send commands here to open specific tabs
    SocketServer {
        id: ipcServer
        active: Quickshell.env("QUICKSHELL_SANDBOX") !== "1"
        path: "/tmp/quickshell-notch.sock"
        handler: Component {
            Socket {
                id: clientSocket
                parser: SplitParser {
                    onRead: function(data) {
                        var cmd = data.trim();
                        if (cmd === "nook") {
                            notchComp.toggleTab(0);
                        } else if (cmd === "apps" || cmd === "tray") {
                            notchComp.toggleTab(1);
                        } else if (cmd === "walls") {
                            notchComp.toggleTab(2);
                        } else if (cmd === "stats") {
                            notchComp.toggleTab(3);
                        } else if (cmd.startsWith("tab:")) {
                            var tabIdxNum = parseInt(cmd.split(":")[1]);
                            if (!isNaN(tabIdxNum) && tabIdxNum >= 0 && tabIdxNum <= 3) {
                                notchComp.switchTab(tabIdxNum);
                            }
                        } else if (cmd.startsWith("settings:tab:")) {
                            var tabIdx = parseInt(cmd.split(":")[2]);
                            if (!isNaN(tabIdx) && tabIdx >= 0 && tabIdx <= 4) {
                                settingsUnloadTimer.stop();
                                settingsLoader.targetTab = tabIdx;
                                if (!settingsLoader.active) {
                                    settingsLoader.active = true;
                                } else if (settingsLoader.item) {
                                    settingsLoader.item.isOpen = true;
                                    settingsLoader.item.currentTab = tabIdx;
                                }
                            }
                        } else if (cmd === "settings") {
                            settingsUnloadTimer.stop();
                            if (!settingsLoader.active) {
                                settingsLoader.active = true;
                            } else if (settingsLoader.item) {
                                settingsLoader.item.toggle();
                            }
                        } else if (cmd === "audio") {
                            notchComp.toggleAudioMenu();
                        } else if (cmd === "notifs") {
                            notchComp.toggleNotifMenu();
                        } else if (cmd === "notifs:clear") {
                            notchComp.clearNotifications();
                        } else if (cmd === "wifi") {
                            notchComp.toggleWifiMenu();
                        } else if (cmd === "bluetooth" || cmd === "bt") {
                            notchComp.toggleBluetoothMenu();
                        } else if (cmd === "power") {
                            notchComp.togglePowerMenu();
                        } else if (cmd === "lock") {
                            notchComp.dismissOsd();
                            notchComp.isExpanded = false;
                            notchComp.closeAllDrawers("");
                            lockScreen.lock();
                        } else if (cmd === "toggle") {
                            notchComp.dismissOsd();
                            notchComp.isExpanded = !notchComp.isExpanded;
                            if (notchComp.isExpanded) notchComp.currentPage = 0;
                            notchComp.closeAllDrawers("");
                        } else if (cmd === "close") {
                            notchComp.dismissOsd();
                            notchComp.isExpanded = false;
                            notchComp.closeAllDrawers("");
                        } else if (cmd.startsWith("osd:vol:")) {
                            var v = parseInt(cmd.split(":")[2]);
                            notchComp.isAudioMenuOpen = false;
                            if (!isNaN(v)) notchComp.showOsd("volume", Math.max(0, Math.min(150, v)));
                        } else if (cmd.startsWith("osd:bri:")) {
                            var b = parseInt(cmd.split(":")[2]);
                            notchComp.isAudioMenuOpen = false;
                            if (!isNaN(b)) notchComp.showOsd("brightness", Math.max(0, Math.min(100, b)));
                        } else if (cmd === "reload_settings") {
                            notchComp.refreshNotchSettings();
                        }
                    }
                }
            }
        }
    }

    // iOS-Style Hyprland Settings Window (Lazy-loaded on open, kept warm briefly, then unloaded)
    Timer {
        id: settingsUnloadTimer
        interval: 15000
        repeat: false
        onTriggered: {
            if (settingsLoader.item && !settingsLoader.item.isOpen) {
                settingsLoader.active = false;
            }
        }
    }

    LazyLoader {
        id: settingsLoader
        property int targetTab: -1
        SettingsWindow {
            id: settingsWin
            onNotchSettingsChanged: notchComp.refreshNotchSettings()
            onIsOpenChanged: {
                if (isOpen) settingsUnloadTimer.stop();
                else settingsUnloadTimer.restart();
            }
            Component.onCompleted: {
                if (settingsLoader.targetTab >= 0) {
                    settingsWin.currentTab = settingsLoader.targetTab;
                    settingsLoader.targetTab = -1;
                }
                settingsWin.isOpen = true;
            }
        }
    }
}