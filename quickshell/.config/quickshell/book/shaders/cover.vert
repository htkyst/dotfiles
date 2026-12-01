#version 440
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 surfaceUv;
layout(location = 1) out float facing;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float openAmount;
    float spring;
    float support;
};

void main() {
    const float pi = 3.14159265;
    const float span = 768.0;
    float u = qt_MultiTexCoord0.x;
    float v = qt_MultiTexCoord0.y;
    float wave = sin(pi * openAmount);
    // Integrate a changing tangent along the cover. The spine stays fixed
    // while the outer edge follows an arc and lags behind the hinge.
    float middle = mix(pi * openAmount, 0.15 * wave, support);
    float curvature = wave * mix(-1.65, -0.52, support)
                    + wave * spring * mix(0.23, 0.08, support);
    curvature *= 1.0 + 0.18 * (v - 0.5);
    float start = middle - curvature * 0.5;
    float tangent = start + curvature * u;
    float halfArc = 0.5 * curvature * u;
    float lengthFactor = abs(halfArc) < 0.001 ? 1.0 : sin(halfArc) / halfArc;
    float x = span * u * lengthFactor * cos(start + halfArc);
    float z = span * u * lengthFactor * sin(start + halfArc);
    // Oblique projection exposes the bend along the upper and lower edges.
    vec4 position = qt_Vertex;
    position.x = span + x;
    position.y = qt_Vertex.y - z * (0.19 - 0.075 * (v - 0.5));
    gl_Position = qt_Matrix * position;
    surfaceUv = vec2(u, v);
    facing = cos(tangent);
}
