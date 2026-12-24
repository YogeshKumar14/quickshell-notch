/**
 * Style.qml — macOS NotchNook Design System & Design Tokens
 *
 * Provides a centralized singleton matching macOS and NotchNook design:
 *   - Pure black OLED background (#000000)
 *   - Apple Dark Mode surfaces, cards, borders, and typography labels
 *   - Dynamic Wallust accent color integration (default macOS System Blue #0A84FF)
 *   - Apple semantic status colors (Music Red #FA2D48, Green #30D158, Orange #FF9F0A, Red #FF453A)
 *   - Standardized spring physics profiles (expand, tab, micro-interactions)
 *   - Proportional Apple SF Pro system typography
 */

pragma Singleton
import QtQuick

QtObject {
    // === Pure Black OLED Base & Translucent Apple Dark Glass Surfaces ===
    /** Pure black notch background */
    readonly property color background: "#000000"
    /** Elevated translucent glass card surface (~8% white) */
    readonly property color cardBg: "#14FFFFFF"
    /** Hovered translucent glass card surface (~14% white) */
    readonly property color cardBgHover: "#24FFFFFF"
    /** Hairline glass card border outline (~13% white) */
    readonly property color cardBorder: "#22FFFFFF"

    // === Typography Colors (Stepped White-Alpha for Dynamic Aurora Harmony) ===
    /** Primary readable white text */
    readonly property color textPrimary: "#FFFFFF"
    /** Bright off-white label color (~92% white) */
    readonly property color textBright: "#EBFFFFFF"
    /** Light muted chrome icon/label color (~78% white) */
    readonly property color textLight: "#C7FFFFFF"
    /** Secondary dimmed text for subtitles (~62% white) */
    readonly property color textSecondary: "#9EFFFFFF"
    /** Muted text for captions and placeholders (~44% white) */
    readonly property color textMuted: "#70FFFFFF"
    /** Dark text contrast color when rendered on top of accent */
    readonly property color textOnAccent: "#FFFFFF"

    // === Surface & Item Colors (Apple Dark Glass Alpha Ramp) ===
    readonly property color surfaceDark: "#000000"
    readonly property color surfaceSubtle: "#10FFFFFF"
    readonly property color surfaceHover: "#1EFFFFFF"
    readonly property color surfaceElevated: "#26FFFFFF"
    readonly property color surfaceTrack: "#2EFFFFFF"
    readonly property color surfaceBorderSubtle: "#1EFFFFFF"
    readonly property color borderStrong: "#42FFFFFF"
    readonly property color surfaceWindow: "#161618"
    readonly property color divider: "#1CFFFFFF"
    readonly property color inputBorder: "#28FFFFFF"
    readonly property color controlBorder: "#28FFFFFF"
    readonly property color overlayLight: "#1AFFFFFF"
    readonly property color overlayHover: "#2EFFFFFF"

    // === List Item & Card Delegate Backgrounds (Translucent Glass) ===
    readonly property color itemBg: "#12FFFFFF"
    readonly property color itemBgHover: "#1FFFFFFF"
    readonly property color itemBgActive: "#2CFFFFFF"
    readonly property color itemBorder: "#20FFFFFF"

    // === macOS & iOS Semantic Colors ===
    readonly property color appleMusicRed: "#FA2D48"
    readonly property color systemBlue: "#0A84FF"
    readonly property color appleBlue: "#0A84FF"
    readonly property color warningYellow: "#FFEE88"
    readonly property color batteryBolt: "#FFE81F"
    readonly property color success: "#30D158"
    readonly property color iosGreen: "#30D158"
    readonly property color warning: "#FF9F0A"
    readonly property color danger: "#FF453A"
    readonly property color iosRed: "#FF453A"
    readonly property color iosYellow: "#FFEE88"
    readonly property color purple: "#BF5AF2"
    readonly property color teal: "#64D2FF"

    // === Dynamic Wallust Accent Color (Default macOS System Blue) ===
    /** Dynamic accent color synced from active wallpaper */
    property color accent: "#0A84FF"

    // === Animation & Transition Timing (ms) ===
    /** Micro-interactions: press feedback, icon color switches */
    readonly property int animFast: 120
    /** Standard transitions: opacity, list hovers, dialog fades */
    readonly property int animNormal: 180
    /** Entrance/exit: window scales, large crossfades */
    readonly property int animSlow: 250
    /** Continuous loading spinner cycle duration */
    readonly property int animSpinner: 1000

    // === Spring Physics Profiles ===
    /** Notch expansion spring tension */
    readonly property real springExpandTension: 4.8
    /** Notch expansion spring damping */
    readonly property real springExpandDamping: 0.32
    /** Tab sliding highlight spring tension */
    readonly property real springTabTension: 4.5
    /** Tab sliding highlight spring damping */
    readonly property real springTabDamping: 0.30
    /** Micro-interaction spring tension */
    readonly property real springMicroTension: 4.0
    /** Micro-interaction spring damping */
    readonly property real springMicroDamping: 0.60
    /** Minimum threshold delta to terminate spring oscillation */
    readonly property real springEpsilon: 0.05
    /** Sub-pixel normalized carousel page offset spring threshold (~0.3px across 592px carousel) */
    readonly property real springPageEpsilon: 0.0005
    /** Micro-interaction and button scale spring threshold delta */
    readonly property real springScaleEpsilon: 0.005

    // === Notch Dimensions (px) ===
    readonly property int notchHeightCompact: 30
    readonly property int notchWidthExpanded: 600
    readonly property int notchHeightExpanded: 136

    // === Corner Radii & Unified Drawer Spacing (px) ===
    readonly property int radiusSmall: 6
    readonly property int radiusTile: 8
    readonly property int radiusMedium: 10
    readonly property int radiusLarge: 14
    readonly property int drawerMargin: 14
    readonly property int drawerSpacing: 8
    readonly property int drawerItemHeight: 36
    /** Dynamic notch bottom corner radius synchronized with notch_settings.json */
    property int bottomRadius: 22

    // === System Typography Resolution ===
    function _resolveFont(candidates, fallback) {
        var avail = Qt.fontFamilies();
        for (var i = 0; i < candidates.length; i++) {
            if (avail.indexOf(candidates[i]) !== -1) {
                return candidates[i];
            }
        }
        return fallback;
    }

    // === System Typography ===
    /** Primary body and interface font family (Apple SF Pro / SF Pro Text / Fallbacks) */
    readonly property string fontFamily: _resolveFont(["SF Pro", "SF Pro Text", "Inter", "Helvetica Neue", "Cantarell"], "sans-serif")
    /** Display and prominent heading font family (Apple SF Pro Display / SF Pro / Fallbacks) */
    readonly property string fontFamilyDisplay: _resolveFont(["SF Pro Display", "SF Pro", "Inter", "Helvetica Neue", "Cantarell"], "sans-serif")
    /** Monospace and tabular numbers font family (Apple SF Mono / Fallbacks) */
    readonly property string fontFamilyMono: _resolveFont(["SF Mono", "SF Pro Mono", "Menlo", "Monaco"], "monospace")
    readonly property int fontSizeTiny: 8
    readonly property int fontSizeCaption: 10
    readonly property int fontSizeSmall: 11
    readonly property int fontSizeNormal: 13
    readonly property int fontSizeLarge: 15
    readonly property int fontSizeTitle: 18
    readonly property int fontWeightLight: Font.Light
    readonly property int fontWeightRegular: Font.Normal
    readonly property int fontWeightMedium: Font.Medium
    readonly property int fontWeightSemibold: Font.DemiBold
    readonly property int fontWeightBold: Font.Bold
    readonly property int fontWeightBlack: Font.Black
}
