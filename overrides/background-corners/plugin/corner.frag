#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float boxSize;
    float radius;
    float roundingPower;
    float cornerX;
    float cornerY;
} ubuf;

void main() {
    vec2 uv = qt_TexCoord0;
    float dx = mix(uv.x, 1.0 - uv.x, ubuf.cornerX) * ubuf.boxSize;
    float dy = mix(uv.y, 1.0 - uv.y, ubuf.cornerY) * ubuf.boxSize;

    float px = max(0.0, ubuf.radius - dx);
    float py = max(0.0, ubuf.radius - dy);

    float alpha = 0.0;
    if (ubuf.radius > 0.0 && px > 0.0 && py > 0.0) {
        float p = max(1.0, ubuf.roundingPower);
        float dist = pow(pow(px, p) + pow(py, p), 1.0 / p);
        vec2 grad = vec2(pow(px / dist, p - 1.0), pow(py / dist, p - 1.0));
        float glen = max(length(grad), 1e-4);
        vec2 n = grad / glen;
        float sd = (dist - ubuf.radius) / glen;
        float hw = 0.5 * (abs(n.x) + abs(n.y));
        float cov = smoothstep(-hw, hw, sd);
        alpha = 1.0 - pow(max(0.0, 1.0 - cov), 1.0 / 2.2);
    }

    fragColor = vec4(0.0, 0.0, 0.0, alpha * ubuf.qt_Opacity);
}
