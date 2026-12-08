#version 330
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D InSampler;

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

// Tweak these:
const float THRESHOLD = 0.70;        // how bright a pixel must be to glow
const float KNEE = 0.25;             // softness of the threshold
const float BIG_AREA_STRENGTH = 0.2; // glow kept on big bright areas (snow, sun, sky, full blocks). 0 = none, 1 = same as small lights

const vec2 DIRS[8] = vec2[8](
    vec2(1.0, 0.0), vec2(0.7071, 0.7071), vec2(0.0, 1.0), vec2(-0.7071, 0.7071),
    vec2(-1.0, 0.0), vec2(-0.7071, -0.7071), vec2(0.0, -1.0), vec2(0.7071, -0.7071));

float peak(vec3 c) { return max(c.r, max(c.g, c.b)); }

void main() {
    vec3 c = texture(InSampler, texCoord).rgb;
    float br = peak(c);

    float soft = clamp(br - THRESHOLD + KNEE, 0.0, 2.0 * KNEE);
    soft = soft * soft / (4.0 * KNEE + 1e-4);
    float contrib = max(soft, br - THRESHOLD) / max(br, 1e-4);

    // How much of the surroundings is also bright? Small lights (torch, crystals)
    // are surrounded by darker pixels; snow, sun, sky and full blocks are not.
    vec2 px = 1.0 / vec2(textureSize(InSampler, 0));
    float bright = 0.0;
    for (int i = 0; i < 8; i++) {
        bright += step(THRESHOLD * 0.85, peak(texture(InSampler, texCoord + DIRS[i] * px * 6.0).rgb));
        bright += step(THRESHOLD * 0.85, peak(texture(InSampler, texCoord + DIRS[i] * px * 16.0).rgb));
        bright += step(THRESHOLD * 0.85, peak(texture(InSampler, texCoord + DIRS[i] * px * 30.0).rgb));
    }
    float frac = bright / 24.0;
    float small = 1.0 - smoothstep(0.25, 0.6, frac);
    float weight = mix(BIG_AREA_STRENGTH, 1.0, small);

    // keep the pixel's own colour so the glow is coloured
    fragColor = vec4(c * contrib * weight, 1.0);
}
