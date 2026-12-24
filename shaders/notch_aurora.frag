#version 440

/**
 * notch_aurora.frag — Wallpaper-Synced 3-Stop fBM Aurora + Comet Perimeter Rim
 *
 * Tri-mode GPU SDF shader sharing one continuous pixel-space coordinate system:
 *   u_mode = 0.0 : Full-surface domain-warped fBM aurora inside notchBox
 *   u_mode = 1.0 : Subtle deep base rim + brighter comet arc + comet-only outer halo
 *                  tracing both notchBox and concave top dripping ears
 *   u_mode = 2.0 : Seamless domain-warped fBM aurora clipped to both concave ear wedges
 *
 * Colors (u_colorDark / u_colorMid / u_colorBright) are driven dynamically from
 * QuickShell's Wallust accent (Style.accent) so the aurora morphs with wallpapers.
 *
 * Output is premultiplied RGBA as required by Qt6 ShaderEffect.
 */

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float u_time;       // continuous phase wrapping cleanly at exact period 2.0
    float u_width;      // shader item width (px)
    float u_height;     // shader item height (px)
    float u_bodyW;      // notchBox.width (px)
    float u_bodyH;      // notchBox.height (px)
    float u_radius;     // notchBox bottom corner radius (px)
    float u_ear;        // effective top concave ear size (px, 0 when disabled)
    float u_intensity;  // 0.0 (idle/compact) -> 1.0 (expanded/drawer/OSD)
    float u_audio;      // smoothed overall audio energy 0..1
    float u_beat;       // snappy bass/kick transient pulse 0..1
    float u_motion;     // spring-morph & tab-switch kinetic surge 0..1
    float u_mode;       // 0.0 = body aurora, 1.0 = outer rim + comet halo, 2.0 = ear aurora
    vec4 u_colorDark;   // deep shadow tone & resting hairline rim
    vec4 u_colorMid;    // primary wallpaper-derived aurora tone
    vec4 u_colorBright; // luminous ridge highlight & comet tip glint
    vec4 u_wave;        // x: signed horizontal flow, y: signed vertical flow, z: tab sweep pos (0..1), w: ambient breath (0..1)
    vec4 u_pulse;       // x: OSD focus pos (0..1), y: OSD active strength (0..1), z: notif downward wave (0..1), w: beat radial phase (0..1)
    vec4 u_auroraCfg;   // x: bloom gain, y: base rim enabled (0/1), z: base rim opacity, w: base rim thickness (px)
    vec4 u_cometCfg;    // x: comet enabled (0/1), y: comet flare multiplier, z: reserved (1.0), w: reserved (1.0)
} ubuf;

const float PI = 3.14159265359;
const float TWO_PI = 6.28318530718;

// Subtle screen-space dither to prevent 8-bit banding into OLED black
float dither(vec2 coord) {
    return (fract(sin(dot(coord, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * (1.0 / 255.0);
}

// Exact Euclidean SDF for top-edge anchored notch body (open upward at y <= 0)
// optionally unioned with concave top dripping ears of radius `ear`.
// Returns < 0 inside solid notch/ear, 0 on outer contour, > 0 outside in air.
float sdNotchContour(vec2 localPx, float bodyW, float bodyH, float rad, float ear) {
    float px = abs(localPx.x);
    float py = localPx.y;
    float halfW = bodyW * 0.5;
    // Match Qt Quick Rectangle radius clamping (max corner radius is min(width, height) / 2)
    float r = clamp(rad, 0.0, min(halfW, bodyH * 0.5));

    float boxDx = px - (halfW - r);
    float boxDy = py - (bodyH - r);
    vec2 q = vec2(boxDx, max(boxDy, 0.0));
    float dBody = length(max(q, vec2(0.0))) + min(max(boxDx, boxDy), 0.0) - r;

    if (ear <= 0.5) {
        return dBody;
    }

    vec2 cEar = vec2(halfW + ear, ear);
    float dCut = ear - length(vec2(px, py) - cEar);

    if (py <= ear) {
        if (px >= halfW + ear) {
            return length(vec2(px - (halfW + ear), max(py, 0.0)));
        } else if (px >= halfW) {
            return dCut;
        } else {
            return max(py - bodyH, dCut);
        }
    }

    return dBody;
}

// Soft elliptical Gaussian bloom helper (smooth, zero cloud/noise blotches)
float softBloom(vec2 p, vec2 center, vec2 radii) {
    vec2 d = (p - center) / max(radii, vec2(0.01));
    return exp(-dot(d, d) * 1.65);
}

// Shared pixel-space soft drifting blooms (identical across body & concave ears)
vec4 evalAuroraBloom(vec2 localPx, float bodyW, float bodyH, float intensity, float audio, float beat, float motion, float t) {
    float bloomGain = max(ubuf.u_auroraCfg.x, 0.0);
    if (bloomGain <= 0.001) {
        return vec4(0.0);
    }

    float flowX = ubuf.u_wave.x;
    float flowY = ubuf.u_wave.y;
    float wavePos = ubuf.u_wave.z;
    float breath = clamp(ubuf.u_wave.w, 0.0, 1.0);
    float osdPos = ubuf.u_pulse.x;
    float osdAmt = clamp(ubuf.u_pulse.y, 0.0, 1.0);
    float notifWave = clamp(ubuf.u_pulse.z, 0.0, 1.0);
    float ripplePhase = clamp(ubuf.u_pulse.w, 0.0, 1.0);

    float halfW = max(bodyW * 0.5, 1.0);
    float h = max(bodyH, 1.0);
    float nx = clamp(localPx.x / max(bodyW, 1.0) + 0.5, 0.0, 1.0);
    float ny = clamp(localPx.y / h, 0.0, 1.0);
    vec2 centerNorm = vec2(localPx.x / halfW, (localPx.y - h * 0.45) / max(h * 0.55, 1.0));
    float rDist = length(centerNorm);

    // Normalized notch coordinates centered at (0, 0.5) so blooms scale identically on compact, expanded & drawers
    vec2 uv = vec2(localPx.x / halfW, ny);
    // Directional drift offsets from expand/collapse & tab switches
    vec2 shift = vec2(flowX * 0.28, flowY * 0.26);
    float expandScale = 1.0 + breath * 0.10 + audio * 0.12 + beat * 0.22 + motion * 0.16;

    // 1. Primary wide drifting bloom (glides across notch & sways dynamically with audio/beats)
    float audioGlide = sin(t * TWO_PI * 2.0) * (audio * 0.18 + beat * 0.20);
    vec2 c1 = vec2(sin(t * TWO_PI) * 0.62 + audioGlide, 0.72 + cos(t * PI) * 0.22) + shift;
    float b1 = softBloom(uv, c1, vec2(0.76, 0.72) * expandScale);

    // 2. Counter-orbiting luminous bloom (reaches smoothly up across both concave ears)
    vec2 c2 = vec2(-sin(t * TWO_PI + 0.85) * 0.78 - audioGlide * 0.85, 0.34 + sin(t * PI + 1.1) * 0.28) - shift * 0.55;
    float b2 = softBloom(uv, c2, vec2(0.68, 0.64) * expandScale);

    // 3. Slow deep anchor bloom keeping the dark OLED mood grounded
    vec2 c3 = vec2(cos(t * PI) * 0.45, 0.90 + sin(t * PI) * 0.12) + shift * 0.40;
    float b3 = softBloom(uv, c3, vec2(0.95, 0.78) * (0.95 + breath * 0.12 + audio * 0.10));

    // 4. Center radial bloom waking on beats, ambient breath & spring expansion (skip when zero)
    float centerBoost = clamp(beat * 0.95 + motion * 0.70 + breath * 0.28, 0.0, 1.2);
    float b4 = centerBoost > 0.004
        ? softBloom(uv, vec2(0.0, 0.58 + flowY * 0.18), vec2(0.62, 0.58) * (0.85 + centerBoost * 0.35)) * centerBoost
        : 0.0;

    // Spatial event blooms (fast x*x instead of pow(x,2.0), branch-skipped when inactive)
    float beatRing = 0.0;
    if (beat > 0.008 || audio > 0.02) {
        float dr = (rDist - (0.12 + ripplePhase * 1.05)) * 3.4;
        beatRing = exp(-dr * dr) * (beat * 0.80 + audio * 0.22);
    }
    float tabSweep = 0.0;
    float absFlowX = abs(flowX);
    if (absFlowX > 0.005) {
        float dx = (nx - wavePos) * 2.8;
        tabSweep = exp(-dx * dx) * min(absFlowX * 1.15, 1.0);
    }
    float osdGlow = 0.0;
    if (osdAmt > 0.005) {
        float ox = (nx - osdPos) * 2.6;
        osdGlow = exp(-ox * ox) * osdAmt;
    }
    float notifGlow = 0.0;
    if (notifWave > 0.005) {
        float oy = (ny - (1.0 - notifWave) * 1.10) * 2.8;
        notifGlow = exp(-oy * oy) * notifWave;
    }
    float waveBoost = clamp(beatRing * 0.58 + tabSweep * 0.52 + osdGlow * 0.48 + notifGlow * 0.60, 0.0, 1.0);

    // Pure soft blend of wallpaper-derived 3-stop colors
    vec3 cDark = ubuf.u_colorDark.rgb;
    vec3 cMid = ubuf.u_colorMid.rgb;
    vec3 cBright = ubuf.u_colorBright.rgb;
    vec3 colSum = cMid * (b1 * 0.95)
                + cBright * (b2 * 0.78 + b4 * 0.65 + waveBoost * 0.82)
                + cDark * (b3 * 0.85);
    float weight = max(b1 * 0.95 + b2 * 0.78 + b3 * 0.85 + b4 * 0.65 + waveBoost * 0.82, 0.001);
    vec3 col = colSum / weight;

    // Fast algebraic falloff curve (replaces expensive pow() transcendental)
    float totalBloom = clamp(max(max(b1, b2), max(b3 * 0.78, b4 * 0.70)), 0.0, 1.0);
    float eMix = clamp(beat * 0.75 + motion * 0.55 + breath * 0.25, 0.0, 1.0);
    float energy = totalBloom * mix(mix(totalBloom, 1.0, 0.58), mix(totalBloom, 1.0, 0.88), eMix);

    // Subtle tone compression preserves rich saturation
    col = col / (1.0 + col * 0.20);

    // Subtle center darkening scrim (~15% softer right behind text labels for crisp readability)
    vec2 cNorm = vec2(localPx.x / max(bodyW * 0.46, 1.0), (localPx.y - h * 0.50) / max(h * 0.52, 1.0));
    float centerScrim = 1.0 - 0.15 * exp(-dot(cNorm, cNorm) * 1.65);

    // Ambient breath pulses softly across ALL states; audio/beat/motion blooms surge fluidly
    float baseAlpha = 0.16 + 0.08 * breath + 0.12 * intensity + 0.16 * audio + 0.18 * beat + 0.12 * motion;
    float alpha = clamp(((baseAlpha * energy + waveBoost * 0.22) * bloomGain) * centerScrim + dither(gl_FragCoord.xy), 0.0, 0.72);

    return vec4(col * alpha, alpha);
}

void main() {
    vec2 localPx = vec2((qt_TexCoord0.x - 0.5) * ubuf.u_width, qt_TexCoord0.y * ubuf.u_height);
    float px = abs(localPx.x);
    float py = localPx.y;

    float bodyW = max(ubuf.u_bodyW, 1.0);
    float bodyH = max(ubuf.u_bodyH, 1.0);
    float halfW = bodyW * 0.5;
    float ear = max(ubuf.u_ear, 0.0);
    float intensity = clamp(ubuf.u_intensity, 0.0, 1.0);
    float audio = clamp(ubuf.u_audio, 0.0, 1.0);
    float beat = clamp(ubuf.u_beat, 0.0, 1.0);
    float motion = clamp(ubuf.u_motion, 0.0, 1.0);

    if (ubuf.u_mode < 0.5) {
        // =====================================================================
        // MODE 0: Full-Surface Soft Blooms inside notchBox (rounded-bottom SDF)
        // =====================================================================
        if (ubuf.u_auroraCfg.x <= 0.001) {
            fragColor = vec4(0.0);
            return;
        }
        float d = sdNotchContour(localPx, bodyW, bodyH, ubuf.u_radius, 0.0);
        float insideMask = smoothstep(0.6, -0.6, d);
        if (insideMask <= 0.001) {
            fragColor = vec4(0.0);
            return;
        }
        vec4 aurora = evalAuroraBloom(localPx, bodyW, bodyH, intensity, audio, beat, motion, ubuf.u_time);
        fragColor = aurora * insideMask * ubuf.qt_Opacity;
        return;
    }

    // =========================================================================
    // MODE 1 (Unified): Seamless Ear Bloom + Hairline Base Rim + Comet + Halo
    // Fast interior reject skips ~85% of pixels deep inside notchBox immediately
    // =========================================================================
    // Fast interior reject: keeps side strips, bottom strip, and full rounded corner arcs exact at any radius
    float rCorner = clamp(ubuf.u_radius, 0.0, min(halfW, bodyH * 0.5));
    float safeMargin = rCorner + 3.5;
    if (px < halfW - 3.5 && py < bodyH - 3.5 && (px < halfW - safeMargin || py < bodyH - safeMargin)) {
        fragColor = vec4(0.0);
        return;
    }

    float d = sdNotchContour(localPx, bodyW, bodyH, ubuf.u_radius, ear);

    // Check concave ear wedge interior (replaces the separate auroraEarBloomEffect GPU pass)
    vec4 earBloom = vec4(0.0);
    if (ubuf.u_auroraCfg.x > 0.001 && ear > 0.5 && py <= ear + 0.6 && px >= halfW - 0.6 && px <= halfW + ear + 0.2) {
        float dCut = ear - length(vec2(px, py) - vec2(halfW + ear, ear));
        float xMask = smoothstep(halfW - 0.6, halfW + 0.6, px) * smoothstep(halfW + ear + 0.2, halfW + ear - 0.4, px);
        float earMask = smoothstep(0.6, -0.6, dCut) * xMask;
        if (earMask > 0.001) {
            earBloom = evalAuroraBloom(localPx, bodyW, bodyH, intensity, audio, beat, motion, ubuf.u_time) * earMask;
        }
    }

    if ((d > 16.0 || d < -4.0) && earBloom.a <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    vec4 rimOut = vec4(0.0);
    float baseRimEnabled = ubuf.u_auroraCfg.y;
    float baseRimOpacity = max(ubuf.u_auroraCfg.z, 0.0);
    float baseRimThick = max(ubuf.u_auroraCfg.w, 0.25);
    float cometEnabled = ubuf.u_cometCfg.x;
    float cometFlare = max(ubuf.u_cometCfg.y, 0.0);
    bool drawRimOrComet = (baseRimEnabled > 0.5 && baseRimOpacity > 0.001) || (cometEnabled > 0.5 && cometFlare > 0.001);

    if (drawRimOrComet && d <= 16.0 && d >= -4.0) {
        // Only a tiny 1.5px AA fade right against y = 0 so both concave ears stay at full brightness
        float bezelFade = smoothstep(0.0, 1.5, py);

        // Elliptically normalized perimeter parameter (smooth, balanced speed across body & ears)
        vec2 normPos = vec2(
            localPx.x / max(halfW + ear * 0.65, 1.0),
            (py - bodyH * 0.20) / max(bodyH * 0.92, 1.0)
        );
        float perimT = atan(normPos.y, normPos.x) / TWO_PI + 0.5;

        // Audio- & motion-reactive comet tip: strong rhythmic surge across perimeter, sleek restrained flare
        float tipEnergy = clamp(audio * 0.40 + beat * 0.70 + motion * 0.55, 0.0, 1.0);
        float tipSurge = beat * 0.085 + motion * 0.045 + sin(ubuf.u_time * TWO_PI * 3.0) * audio * 0.022;
        float delta = fract(perimT - (ubuf.u_time + tipSurge) + 0.5) - 0.5;
        float tailDecay = mix(7.2, 4.2, clamp(audio * 0.35 + beat * 0.65 + motion * 0.70, 0.0, 1.0));
        float headSharpness = mix(22.0, 14.0, tipEnergy);
        float rawComet = delta >= 0.0 ? exp(-delta * mix(26.0, 19.0, tipEnergy)) : exp(delta * tailDecay);
        float comet = cometEnabled > 0.5 ? rawComet : 0.0;
        float headCore = cometEnabled > 0.5 ? exp(-abs(delta) * headSharpness) : 0.0;
        float tipFlare = smoothstep(0.18, 0.78, headCore);

        // Comet shifts across mid/bright wallpaper tones with a restrained highlight on peaks
        vec3 cometCol = mix(ubuf.u_colorBright.rgb, ubuf.u_colorMid.rgb, smoothstep(0.15, 0.95, comet));
        vec3 rimColor = mix(ubuf.u_colorDark.rgb, cometCol, clamp(comet * 1.10, 0.0, 1.0));
        vec3 hotTipCol = mix(ubuf.u_colorBright.rgb, vec3(1.0), clamp(beat * 0.22 + motion * 0.14 + audio * 0.08, 0.0, 0.30));
        rimColor = mix(rimColor, hotTipCol, tipFlare);

        // Hairline base rim (configurable opacity & thickness); gentle tip swell on bass beats & motion
        float breath = clamp(ubuf.u_wave.w, 0.0, 1.0);
        float tipSwell = headCore * (beat * 0.42 + motion * 0.28 + audio * 0.16) * cometFlare;
        float rimWidth = baseRimThick + 0.10 * breath + 0.12 * intensity + 0.16 * audio + 0.24 * beat + 0.18 * motion + tipSwell;
        float rimCore = smoothstep(rimWidth, 0.10, abs(d + 0.25));
        float baseRimAlpha = baseRimEnabled > 0.5
            ? (baseRimOpacity + 0.06 * breath + 0.06 * intensity + 0.08 * audio + 0.16 * beat + 0.14 * motion)
            : 0.0;
        float cometArcAlpha = comet * cometFlare * (0.64 + 0.16 * intensity + 0.16 * audio + 0.22 * beat + 0.16 * motion);
        float rimAlpha = rimCore * clamp(baseRimAlpha + cometArcAlpha, 0.0, 1.0);

        // Restrained outer halo trails the comet cleanly without blowing out
        float haloAlpha = 0.0;
        if (comet > 0.002 && cometFlare > 0.001 && d > -0.75 && d < 15.0) {
            float outerMask = smoothstep(-0.75, 0.35, d);
            float haloDecay = mix(0.36, 0.23, clamp(comet * 0.65 + headCore * 0.30 + beat * 0.45 + motion * 0.35, 0.0, 1.0));
            float haloStrength = (comet * (0.24 + 0.10 * intensity + 0.14 * audio + 0.20 * beat + 0.16 * motion)
                               + headCore * (beat * 0.12 + motion * 0.08)) * cometFlare;
            haloAlpha = exp(-max(d, 0.0) * haloDecay) * outerMask * haloStrength * smoothstep(15.0, 0.0, d);
        }

        vec3 col = rimColor * (rimAlpha + haloAlpha);
        col = col / (1.0 + col * 0.28);
        float alpha = clamp(rimAlpha + haloAlpha, 0.0, 1.0) * bezelFade;
        col *= bezelFade;
        rimOut = vec4(min(col, vec3(alpha)), alpha);
    }

    // Premultiplied Porter-Duff source-over: rim & halo on top of seamless ear bloom
    fragColor = (rimOut + earBloom * (1.0 - rimOut.a)) * ubuf.qt_Opacity;
}
