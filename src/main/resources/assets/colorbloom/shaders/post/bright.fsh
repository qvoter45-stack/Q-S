#version 330
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D InSampler;

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

// Plain bloom: everything brighter than THRESHOLD glows. No extra rules.
const float THRESHOLD = 0.80;  // lower = more things glow, higher = fewer
const float KNEE = 0.20;       // softness of the threshold

void main() {
    vec3 c = texture(InSampler, texCoord).rgb;
    float br = max(c.r, max(c.g, c.b));
    float soft = clamp(br - THRESHOLD + KNEE, 0.0, 2.0 * KNEE);
    soft = soft * soft / (4.0 * KNEE + 1e-4);
    float contrib = max(soft, br - THRESHOLD) / max(br, 1e-4);
    fragColor = vec4(c * contrib, 1.0);
}
