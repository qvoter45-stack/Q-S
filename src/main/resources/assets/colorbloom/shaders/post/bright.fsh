#version 330
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D InSampler;

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

// Tweak these:
const float THRESHOLD = 0.85;          // brightness needed for grey/white things (snow, sun, sky)
const float THRESHOLD_COLORED = 0.92;  // brightness needed for coloured things (ores, lava, lamps). Higher = flowers/grass stop glowing
const float KNEE = 0.12;               // softness of the threshold
const float DAY_BOOST = 0.10;          // raises thresholds in bright daylight scenes (so sunlit tops/flowers don't glow)
const float BIG_AREA_STRENGTH = 0.2;   // glow kept on big grey/white areas (snow, sun, sky)
const float COLORED_BIG_STRENGTH = 0.9;// glow kept on big COLOURED glowing blocks (lava, glowstone, lamps)
const float EMISSIVE_BOOST = 1.5;      // extra strength for coloured glowing pixels
const float FIRE_BOOST = 1.5;          // extra strength for fire (orange/yellow flames, lava)
const float FIRE_THRESHOLD = 0.72;     // fire starts glowing at this brightness

const vec2 DIRS[8] = vec2[8](
    vec2(1.0, 0.0), vec2(0.7071, 0.7071), vec2(0.0, 1.0), vec2(-0.7071, 0.7071),
    vec2(-1.0, 0.0), vec2(-0.7071, -0.7071), vec2(0.0, -1.0), vec2(0.7071, -0.7071));

float peak(vec3 c) { return max(c.r, max(c.g, c.b)); }

void main() {
    vec3 c = texture(InSampler, texCoord).rgb;
    float br = peak(c);

    // Is the whole scene bright (daytime)? Then be stricter.
    float avg = 0.0;
    for (int ix = 0; ix < 3; ix++) {
        for (int iy = 0; iy < 3; iy++) {
            vec2 uv = vec2(0.2 + 0.3 * float(ix), 0.2 + 0.3 * float(iy));
            avg += dot(texture(InSampler, uv).rgb, vec3(0.2126, 0.7152, 0.0722));
        }
    }
    avg /= 9.0;
    float day = smoothstep(0.15, 0.45, avg);

    // how coloured (saturated) is this pixel? lava/ores/flames = high, snow/sky/sun = low
    float lo = min(c.r, min(c.g, c.b));
    float sat = (br - lo) / max(br, 1e-4);
    float colored = smoothstep(0.35, 0.75, sat);

    // fire: bright orange / yellow-orange (red high, some green, little blue)
    float rr = max(c.r, 1e-4);
    float fire = smoothstep(0.78, 0.95, c.r)
               * (1.0 - smoothstep(0.30, 0.55, c.b / rr))
               * smoothstep(0.20, 0.40, c.g / rr)
               * (1.0 - smoothstep(0.78, 0.92, c.g / rr));

    float thr = mix(THRESHOLD, THRESHOLD_COLORED, colored) + day * DAY_BOOST;
    thr = mix(thr, FIRE_THRESHOLD, fire);
    float soft = clamp(br - thr + KNEE, 0.0, 2.0 * KNEE);
    soft = soft * soft / (4.0 * KNEE + 1e-4);
    float contrib = max(soft, br - thr) / max(br, 1e-4);

    // Small lights are surrounded by darker pixels; big bright areas are not.
    vec2 px = 1.0 / vec2(textureSize(InSampler, 0));
    float bright = 0.0;
    for (int i = 0; i < 8; i++) {
        bright += step(0.7, peak(texture(InSampler, texCoord + DIRS[i] * px * 6.0).rgb));
        bright += step(0.7, peak(texture(InSampler, texCoord + DIRS[i] * px * 16.0).rgb));
        bright += step(0.7, peak(texture(InSampler, texCoord + DIRS[i] * px * 30.0).rgb));
    }
    float frac = bright / 24.0;
    float small = 1.0 - smoothstep(0.25, 0.6, frac);
    float weight = mix(BIG_AREA_STRENGTH, 1.0, small);
    weight = max(weight, colored * COLORED_BIG_STRENGTH);
    weight = max(weight, fire);

    float boost = (1.0 + EMISSIVE_BOOST * colored) * (1.0 + FIRE_BOOST * fire);

    // keep the pixel's own colour so the glow is coloured
    fragColor = vec4(c * contrib * weight * boost, 1.0);
}
