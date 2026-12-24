#version 440

/**
 * icon_tint.frag — Ultra-lightweight SVG/icon color tint shader (replaces Qt5Compat ColorOverlay).
 * Eliminates the ~12-23 MB PSS overhead of Qt5Compat.GraphicalEffects and per-icon FBOs.
 * Premultiplied RGBA output for Qt6 ShaderEffect.
 */

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 u_color;
} ubuf;

layout(binding = 1) uniform sampler2D source;

void main() {
    float a = texture(source, qt_TexCoord0).a * ubuf.u_color.a * ubuf.qt_Opacity;
    fragColor = vec4(ubuf.u_color.rgb * a, a);
}
