#version 330
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D InSampler;

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

// The bloom adapts to the scene brightness like an eye:
//  - in the dark (night, caves) even dim glowing pixels bloom (sculk, torches, ores)
//  - in bright daylight only the very brightest saturated pixels bloom
// DAY = thresholds used in full daylight, NIGHT = thresholds used in darkness.
const float THR_COLORED_DAY   = 0.97;  // coloured things (ores, lava, lamps)
const float THR_COLORED_NIGHT = 0.50;
const float THR_GREY_DAY      = 1.10;  // grey/white things (sun, snow, clouds, sky). >1 = never
const float THR_GREY_NIGHT    = 0.80;
const float THR_FIRE_DAY      = 0.92;  // fire / lava / flames
const float THR_FIRE_NIGHT    = 0.60;
const float THR_SPREAD        = 0.50;  // shaded sides of glowing blocks (night only)
const float KNEE = 0.12;               // softness of the thresholds

const float BIG_AREA_STRENGTH = 0.0;    // glow kept on big grey/white areas (0 = none)
const float COLORED_BIG_STRENGTH = 0.9; // glow kept on big, strongly coloured glowing blocks
const float EMISSIVE_BOOST = 1.5;       // extra strength for coloured glowing pixels
const float FIRE_BOOST = 1.5;           // extra strength for fire
const float SPREAD_RADIUS = 10.0;       // how far a bright coloured pixel lends its glow to neighbours (0 = off)

const vec2 DIRS[8] = vec2[8](
    vec2(1.0, 0.0), vec2(0.7071, 0.7071), vec2(0.0, 1.0), vec2(-0.7071, 0.7071),
    vec2(-1.0, 0.0), vec2(-0.7071, -0.7071), vec2(0.0, -1.0), vec2(0.7071, -0.7071));

float peak(vec3 c) { return max(c.r, max(c.g, c.b)); }
float satur(vec3 c) { float p = peak(c); return (p - min(c.r, min(c.g, c.b))) / max(p, 1e-4); }

void main() {
    vec3 c = texture(InSampler, texCoord).rgb;
    float br = peak(c);
    float sat = satur(c);
    vec2 px = 1.0 / vec2(textureSize(InSampler, 0));

    // scene brightness -> how dark is it? (1 = night/cave, 0 = bright day)
    float avg = 0.0;
    for (int ix = 0; ix < 4; ix++) {
        for (int iy = 0; iy < 4; iy++) {
            vec2 uv = vec2(0.15 + 0.233 * float(ix), 0.15 + 0.233 * float(iy));
            avg += dot(texture(InSampler, uv).rgb, vec3(0.2126, 0.7152, 0.0722));
        }
    }
    avg /= 16.0;
    float dark = 1.0 - smoothstep(0.06, 0.30, avg);

    // strongly coloured pixel? (lava, ores, flames yes; blue sky, snow, sun no)
    float colored = smoothstep(0.45, 0.80, sat);

    // fire: bright orange / yellow-orange
    float rr = max(c.r, 1e-4);
    float fire = smoothstep(0.78, 0.95, c.r)
               * (1.0 - smoothstep(0.30, 0.55, c.b / rr))
               * smoothstep(0.20, 0.40, c.g / rr)
               * (1.0 - smoothstep(0.78, 0.92, c.g / rr));

    // shaded sides of glowing blocks: next to a very bright coloured pixel (dark scenes only)
    float near = 0.0;
    for (int i = 0; i < 8; i++) {
        vec3 s = texture(InSampler, texCoord + DIRS[i] * px * SPREAD_RADIUS).rgb;
        near = max(near, step(0.95, peak(s)) * step(0.5, satur(s)));
    }
    float spread = near * step(0.45, sat) * step(0.4, br) * smoothstep(0.3, 0.7, dark) * step(0.5, SPREAD_RADIUS);

    float thrColored = mix(THR_COLORED_DAY, THR_COLORED_NIGHT, dark);
    float thrGrey    = mix(THR_GREY_DAY, THR_GREY_NIGHT, dark);
    float thrFire    = mix(THR_FIRE_DAY, THR_FIRE_NIGHT, dark);

    float thr = mix(thrGrey, thrColored, colored);
    thr = mix(thr, THR_SPREAD, spread);
    thr = mix(thr, thrFire, fire);

    float soft = clamp(br - thr + KNEE, 0.0, 2.0 * KNEE);
    soft = soft * soft / (4.0 * KNEE + 1e-4);
    float contrib = max(soft, br - thr) / max(br, 1e-4);

    // Small lights are surrounded by darker pixels; big bright areas are not.
    float bright = 0.0;
    for (int i = 0; i < 8; i++) {
        bright += step(0.7, peak(texture(InSampler, texCoord + DIRS[i] * px * 6.0).rgb));
        bright += step(0.7, peak(texture(InSampler, texCoord + DIRS[i] * px * 16.0).rgb));
        bright += step(0.7, peak(texture(InSampler, texCoord + DIRS[i] * px * 30.0).rgb));
    }
    float frac = bright / 24.0;
    float small = 1.0 - smoothstep(0.25, 0.6, frac);
    float bigColored = smoothstep(0.55, 0.85, sat) * COLORED_BIG_STRENGTH;
    float weight = max(mix(BIG_AREA_STRENGTH, 1.0, small), bigColored);
    weight = max(weight, fire);

    float boost = (1.0 + EMISSIVE_BOOST * colored) * (1.0 + FIRE_BOOST * fire);

    // keep the pixel's own colour so the glow is coloured
    fragColor = vec4(c * contrib * weight * boost, 1.0);
}
