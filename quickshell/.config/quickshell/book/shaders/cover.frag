#version 440
layout(location = 0) in vec2 surfaceUv;
layout(location = 1) in float facing;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float openAmount;
    float spring;
    float support;
};
layout(binding = 1) uniform sampler2D coverArt;
layout(binding = 2) uniform sampler2D spreadArt;

void main() {
    float u = surfaceUv.x;
    vec2 uv = vec2(0.5 + u * 0.5, surfaceUv.y);
    vec4 color;
    if (support > 0.5) {
        color = texture(spreadArt, uv);
    } else if (facing < 0.0) {
        color = texture(spreadArt, vec2(1.0 - uv.x, uv.y));
    } else {
        color = texture(coverArt, uv);
        // The supplied photograph includes a background around the cover.
        // Use the open book's alpha as its silhouette away from the closed pose.
        color *= mix(1.0, texture(spreadArt, uv).a, smoothstep(0.0, 0.12, openAmount));
    }
    float wave = sin(3.14159265 * openAmount);
    float grazing = 1.0 - min(1.0, abs(facing));
    float shade = 1.0 - wave * (0.32 * grazing + 0.14 * exp(-8.0 * u));
    fragColor = vec4(color.rgb * shade, color.a) * qt_Opacity;
}
