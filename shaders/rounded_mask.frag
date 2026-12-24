#version 440

/**
 * rounded_mask.frag — Antialiased rounded-rectangle SDF mask shader (replaces Qt5Compat OpacityMask).
 * Zero extra mask Item/FBO allocation; supports smooth animated corner radii.
 * Premultiplied RGBA output for Qt6 ShaderEffect.
 */

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float u_width;
    float u_height;
    float u_radius;
} ubuf;

layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 halfSize = max(vec2(ubuf.u_width, ubuf.u_height) * 0.5, vec2(1.0));
    float r = clamp(ubuf.u_radius, 0.0, min(halfSize.x, halfSize.y));
    vec2 p = (qt_TexCoord0 - 0.5) * halfSize * 2.0;
    vec2 q = abs(p) - halfSize + r;
    float dist = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
    float mask = clamp(0.5 - dist, 0.0, 1.0);
    vec4 c = texture(source, qt_TexCoord0);
    float op = mask * ubuf.qt_Opacity;
    fragColor = vec4(c.rgb * op, c.a * op);
}
