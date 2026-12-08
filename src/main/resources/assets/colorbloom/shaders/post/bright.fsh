#version 330

uniform sampler2D InSampler;

layout(std140) uniform SamplerInfo {
    vec2 OutSize;
    vec2 InSize;
};

layout(std140) uniform BloomConfig {
    float Threshold;
    float Knee;
};

in vec2 texCoord;
out vec4 fragColor;

void main() {
    vec3 c = texture(InSampler, texCoord).rgb;
    float br = max(c.r, max(c.g, c.b));

    // soft-knee threshold
    float soft = clamp(br - Threshold + Knee, 0.0, 2.0 * Knee);
    soft = soft * soft / (4.0 * Knee + 1e-4);
    float contrib = max(soft, br - Threshold) / max(br, 1e-4);

    // keeps the pixel's own colour -> bloom is automatically coloured
    fragColor = vec4(c * contrib, 1.0);
}
