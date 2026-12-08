#version 330
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D InSampler;

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

// Tweak these:
const float THRESHOLD = 0.75;          // brightness needed for grey/white things (snow, sun, sky)
const float THRESHOLD_COLORED = 0.60;  // brightness needed for strongly coloured things (ores, lava, flames)
const float KNEE = 0.20;               // softness of the threshold
const float BIG_AREA_STRENGTH = 0.2;   // glow kept on big grey/white areas (snow, sun, sky). 0 = none
const float COLORED_BIG_STRENGTH = 0.9;// glow kept on big COLOURED glowing blocks (lava, glowstone, lamps)
const float EMISSIVE_BOOST = 1.5;      // extra strength for coloured glowing pixels (1.5 = 2.5x)

const vec2 DIRS[8] = vec2[8](
    vec2(1.0, 0.0), vec2(0.7071, 0.7071), vec2(0.0, 1.0), vec2(-0.7071, 0.7071),
    vec2(-1.0, 0.0), vec2(-0.7071, -0.7071), vec2(0.0, -1.0), vec2(0.7071, -0.7071));

float peak(vec3 c) { return max(c.r, max(c.g, c.b)); }

void main() {
    vec3 c = texture(InSampler, texCoord).rgb;
    float br = peak(c);

    // how coloured (saturated) is this pixel? lava/ores/flames = high, snow/sky/sun = low
    float lo = min(c.r, min(c.g, c.b));
    float sat = (br - lo) / max(br, 1e-4);
    float colored = smoothstep(0.35, 0.75, sat);

    float thr = mix(THRESHOLD, THRESHOLD_COLORED, colored);
    float soft = clamp(br - thr + KNEE, 0.0, 2.0 * KNEE);
    soft = soft * soft / (4.0 * KNEE + 1e-4);
    float contrib = max(soft, br - thr) / max(br, 1e-4);

    // Small lights are surrounded by darker pixels; big bright areas are not.
    vec2 px = 1.0 / vec2(textureSize(InSampler, 0));
    float bright = 0.0;
    for (int i = 0; i < 8; i++) {
        bright += step(THRESHOLD_COLORED * 0.85, peak(texture(InSampler, texCoord + DIRS[i] * px * 6.0).rgb));
        bright += step(THRESHOLD_COLORED * 0.85, peak(texture(InSampler, texCoord + DIRS[i] * px * 16.0).rgb));
        bright += step(THRESHOLD_COLORED * 0.85, peak(texture(InSampler, texCoord + DIRS[i] * px * 30.0).rgb));
    }
    float frac = bright / 24.0;
    float small = 1.0 - smoothstep(0.25, 0.6, frac);
    float weight = mix(BIG_AREA_STRENGTH, 1.0, small);
    weight = max(weight, colored * COLORED_BIG_STRENGTH);

    float boost = 1.0 + EMISSIVE_BOOST * colored;

    // keep the pixel's own colour so the glow is coloured
    fragColor = vec4(c * contrib * weight * boost, 1.0);
}
