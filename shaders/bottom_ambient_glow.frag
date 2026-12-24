#version 440

/**
 * bottom_ambient_glow.frag — High-Contrast Cyberpunk Dual-Neon Liquid Wave
 *
 * Designed to stay razor-sharp over ANY wallpaper (dark, bright, pastel, or busy):
 *   - Deep obsidian glass scrim backing inside the wave body + delicate CRT scanlines
 *   - Subtle dark contrast cuff directly behind each neon laser crest
 *   - Complementary dual-neon palette (auto hue-shifted ~165 deg) with luminance floor
 *   - Exact integer phase multipliers (100% seamless loop, zero periodic snap)
 *   - Unconditional fwidth() at top of main() (zero 2x2 quad artifacts)
 *
 * Premultiplied RGBA output as required by Qt6 ShaderEffect.
 */

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float u_time;       // continuous phase wrapping cleanly at exact period 1.0
    float u_energy;     // smoothed overall audio energy 0..1
    float u_beat;       // snappy bass transient 0..1
    float u_opacity;    // user opacity multiplier 0.15..1.0
    vec4 u_colorDark;   // deep grounding tone
    vec4 u_colorMid;    // primary wallpaper/aurora tone
    vec4 u_colorBright; // luminous neon crest tone
    vec4 u_bands0;      // mirrored bands 0..3 (sub-bass -> low-mid)
    vec4 u_bands1;      // mirrored bands 4..7 (mid -> treble)
} ubuf;

const float TWO_PI = 6.28318530718;

float dither(vec2 coord) {
    return (fract(sin(dot(coord, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * (1.0 / 255.0);
}

// Fast RGB hue rotation (Rodrigues formula around luminance axis)
vec3 hueRotate(vec3 col, float angleRad) {
    const vec3 k = vec3(0.57735);
    float cosA = cos(angleRad);
    return col * cosA + cross(k, col) * sin(angleRad) + k * dot(k, col) * (1.0 - cosA);
}

// Boosts saturation & luminance floor so neon crests stay vivid over both dark and bright wallpapers
vec3 boostNeon(vec3 col) {
    float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
    // Gentle chroma lift keeps crests electric rather than washing to pastel grey on light skies
    col = clamp(vec3(lum) + (col - vec3(lum)) * 1.24, 0.0, 1.0);
    lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
    float scale = lum < 0.52 ? (0.52 / max(lum, 0.08)) : 1.06;
    return clamp(col * min(scale, 2.3), 0.0, 1.35);
}

float bandAt(int idx) {
    if (idx <= 0) return ubuf.u_bands0.x;
    if (idx == 1) return ubuf.u_bands0.y;
    if (idx == 2) return ubuf.u_bands0.z;
    if (idx == 3) return ubuf.u_bands0.w;
    if (idx == 4) return ubuf.u_bands1.x;
    if (idx == 5) return ubuf.u_bands1.y;
    if (idx == 6) return ubuf.u_bands1.z;
    return ubuf.u_bands1.w;
}

// Smooth cubic interpolation across 8 mirrored frequency bands [0..1]
float sampleSpectrum(float d) {
    float pos = clamp(d, 0.0, 1.0) * 7.0;
    int i0 = int(floor(pos));
    int i1 = min(7, i0 + 1);
    float f = pos - float(i0);
    float t = f * f * (3.0 - 2.0 * f);
    return mix(bandAt(i0), bandAt(i1), t);
}

// Renders one high-contrast cyberpunk neon-edged wave ribbon (premultiplied RGBA)
// Returns crestEdgeWeight in w (used to keep the laser crest & cuff sharp even at lower opacity)
void evalCyberWave(float yB, float waveH, vec3 fillCol, vec3 neonCol, float fillMaxAlpha, float crestAlpha, float scanline, float gridGlow, float beat, float aa, out vec4 outCol, out float crestEdge) {
    float dist = waveH - yB;
    float ad = abs(dist);
    float inside = smoothstep(-aa, aa, dist);
    float depthT = clamp(dist / max(waveH, 0.08), 0.0, 1.0);

    // 1. Deep smoked-obsidian glass scrim keeps scanlines, synth-grid & crests crisp over ANY bright/pastel sky
    vec3 scrimCol = mix(vec3(0.010, 0.012, 0.024), fillCol, 0.36);
    float bodyAlpha = inside * fillMaxAlpha * mix(1.0, 0.64, depthT) * scanline;

    // 2. Crisp dark optical contrast cuff tightly hugging the crest (separates laser edge from bright clouds/art)
    float darkCuff = ad < aa * 8.0 ? exp(-ad / max(aa * 2.9, 0.005)) * 0.68 : 0.0;

    // 3. Saturated electric neon halo around crest
    float halo = ad < 0.22 ? exp(-ad * mix(19.0, 12.5, beat)) * crestAlpha * (dist < 0.0 ? 0.44 : 0.32) : 0.0;

    // 4. Dual-layer laser crest: electric neon shoulder + tight crisp white plasma center
    float crestShoulder = smoothstep(aa * 2.05, aa * 0.35, ad) * crestAlpha;
    float crestHot      = smoothstep(aa * 0.80, 0.0, ad) * (0.68 + 0.26 * beat);
    vec3 crestColor = mix(neonCol, vec3(1.0), clamp(crestHot, 0.0, 0.78));

    // Composite dark backing first (smoked body + tight cuff), then additive neon glow & plasma line on top
    float baseA = clamp(bodyAlpha + darkCuff * (1.0 - bodyAlpha), 0.0, 0.90);
    vec3 baseRgb = scrimCol * bodyAlpha + vec3(0.008, 0.010, 0.020) * (darkCuff * (1.0 - bodyAlpha));

    vec3 glowRgb = neonCol * (halo + inside * gridGlow * 0.84) + crestColor * crestShoulder;
    float glowA = clamp(halo + inside * gridGlow * 0.50 + crestShoulder, 0.0, 1.0);

    vec3 outRgb = glowRgb + baseRgb * (1.0 - glowA * 0.54);
    float outA = clamp(glowA + baseA * (1.0 - glowA), 0.0, 0.97);
    outCol = vec4(min(outRgb, vec3(outA)), outA);
    crestEdge = clamp(max(crestShoulder, darkCuff * 0.85), 0.0, 1.0);
}

void main() {
    // Compute fwidth() unconditionally BEFORE any early return (prevents 2x2 quad derivative artifacts!)
    float yB = 1.0 - qt_TexCoord0.y; // 0 = bottom bezel, 1 = top edge
    float aa = max(fwidth(yB) * 1.15, 0.006);

    float masterOp = clamp(ubuf.u_opacity, 0.0, 1.0) * ubuf.qt_Opacity;
    if (masterOp <= 0.002) {
        fragColor = vec4(0.0);
        return;
    }

    float x = qt_TexCoord0.x;
    // u_time wraps strictly at 1.0; ALL time multipliers MUST be exact integers (zero periodic snap!)
    float t = ubuf.u_time * TWO_PI;
    float energy = clamp(ubuf.u_energy, 0.0, 1.0);
    float beat = clamp(ubuf.u_beat, 0.0, 1.0);

    // Mirrored center-outward spectrum with fast algebraic ridge shaping (no pow())
    float dx = abs(x - 0.5) * 2.0;
    float specA = sampleSpectrum(dx * 0.94);
    float specB = sampleSpectrum(clamp(dx * 0.86 + 0.10, 0.0, 1.0));
    float ridgeA = specA * (1.18 - 0.18 * specA);
    float ridgeB = specB * (1.18 - 0.18 * specB);

    // Exact integer time harmonics: 1.0, 2.0, -2.0, -1.0 (100% seamless loop forever!)
    float sway1 = sin(x * TWO_PI * 1.80 + t) * (0.042 + 0.080 * energy + 0.045 * beat)
                + sin(x * TWO_PI * 4.20 - t * 2.0) * (0.014 + 0.048 * ridgeA);
    float sway2 = sin(x * TWO_PI * 2.15 - t + 2.0) * (0.036 + 0.072 * energy + 0.038 * beat)
                + cos(x * TWO_PI * 5.00 + t * 2.0) * (0.012 + 0.042 * ridgeB);

    float hBack  = clamp(0.15 + ridgeA * 0.46 + beat * 0.14 * (1.0 - dx * 0.45) + sway1, 0.05, 0.90);
    float hFront = clamp(0.10 + ridgeB * 0.36 + beat * 0.11 * (1.0 - dx * 0.35) + sway2, 0.03, 0.80);

    // Fast empty-sky reject: skips ~55-70% of all pixels above the tallest wave crest!
    if (yB > max(hBack, hFront) + 0.22) {
        fragColor = vec4(0.0);
        return;
    }

    // Subtle CRT scanline texture inside wave body
    float scanline = 0.84 + 0.16 * sin(gl_FragCoord.y * 2.2);

    // Crisp perspective synth-grid hugging bottom bezel (integer scroll 2.0 = zero wrap snap)
    float gridLine = 0.0;
    if (yB < 0.38) {
        float gridFade = exp(-yB * 7.2);
        float gx = abs(fract((x - 0.5) * (16.0 - yB * 10.0) + 0.5) - 0.5);
        float gy = abs(fract(yB * 10.0 - ubuf.u_time * 2.0) - 0.5);
        gridLine = smoothstep(0.065, 0.0, min(gx, gy)) * gridFade * (0.50 + 0.50 * energy + 0.35 * beat);
    }

    // Complementary dual-neon palette with automatic chroma & luminance boost
    vec3 neonPrimary = boostNeon(ubuf.u_colorBright.rgb);
    vec3 neonAlt = boostNeon(hueRotate(neonPrimary, 2.88));
    vec3 backFill  = mix(ubuf.u_colorDark.rgb, neonAlt, 0.38);
    vec3 frontFill = mix(ubuf.u_colorDark.rgb, ubuf.u_colorMid.rgb, 0.56);

    vec4 backWave, frontWave;
    float backCrest, frontCrest;
    evalCyberWave(yB, hBack,  backFill,  neonAlt,     0.64, 0.92 + 0.08 * energy, scanline, gridLine, beat, aa, backWave,  backCrest);
    evalCyberWave(yB, hFront, frontFill, neonPrimary, 0.60, 0.96 + 0.04 * energy, scanline, gridLine, beat, aa, frontWave, frontCrest);

    vec4 combined;
    combined.rgb = frontWave.rgb + backWave.rgb * (1.0 - frontWave.a * 0.58);
    combined.a   = clamp(frontWave.a + backWave.a * (1.0 - frontWave.a), 0.0, 0.97);

    combined.rgb = combined.rgb / (1.0 + combined.rgb * 0.06);

    // Keep crest + dark optical cuff crisp even at default opacity (~0.75); qt_Opacity still fades linearly to 0
    float uOp = clamp(ubuf.u_opacity, 0.0, 1.0);
    float crestEdge = max(backCrest, frontCrest);
    float effOp = mix(uOp, min(1.0, uOp * 1.32), crestEdge * 0.62) * ubuf.qt_Opacity;

    float d = dither(gl_FragCoord.xy);
    combined.rgb = clamp(combined.rgb * effOp + d * combined.a, 0.0, 1.0);
    combined.a   = clamp(combined.a * effOp, 0.0, 0.97);
    combined.rgb = min(combined.rgb, vec3(combined.a));

    fragColor = combined;
}
