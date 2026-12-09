#version 330
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D InSampler;

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

// Brightness needed for a pixel to glow (lower = more glows).
// DAY = value used in full daylight, NIGHT = value used in darkness.
// If too many things glow by day (leaves, flowers), RAISE the DAY values.
// If too few things glow by day, LOWER them.
const float THR_COLORED_DAY   = 0.84;  // coloured things (ores, lava, lamps)
const float THR_VIVID_DAY     = 0.60;  // VERY saturated things by day (sides of glowing blocks: glowstone, lava, lamps)
const float THR_COLORED_NIGHT = 0.30;
const float THR_GREY_DAY      = 1.10;  // grey/white things (sun, snow, clouds, sky). >1 = never glow
const float THR_GREY_NIGHT    = 0.60;
const float THR_FIRE_DAY      = 0.74;  // fire / lava / flames
const float THR_FIRE_NIGHT    = 0.40;
const float THR_SPREAD_DAY    = 0.76;  // shaded sides of glowing blocks
const float THR_SPREAD_NIGHT  = 0.30;
const float KNEE = 0.12;               // softness of the thresholds

const float BIG_AREA_STRENGTH = 0.0;    // glow kept on big grey/white areas (0 = none)
const float COLORED_BIG_STRENGTH = 0.9; // glow kept on big, strongly coloured glowing blocks
const float EMISSIVE_BOOST = 1.5;       // extra strength for coloured glowing pixels
const float FIRE_BOOST = 1.5;           // extra strength for fire
const float REL_STRENGTH = 0.8;         // darkness only: things much brighter than their surroundings glow (sculk dots, dim lights)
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
    float vivid = smoothstep(0.62, 0.80, sat);

    // fire: bright orange / yellow-orange
    float rr = max(c.r, 1e-4);
    float fire = smoothstep(0.78, 0.95, c.r)
               * (1.0 - smoothstep(0.30, 0.55, c.b / rr))
               * smoothstep(0.20, 0.40, c.g / rr)
               * (1.0 - smoothstep(0.78, 0.92, c.g / rr));

    // shaded sides of glowing blocks: next to a very bright coloured pixel
    float nearBright = 0.0;
    for (int i = 0; i < 8; i++) {
        vec3 s = texture(InSampler, texCoord + DIRS[i] * px * SPREAD_RADIUS).rgb;
        nearBright = max(nearBright, step(0.95, peak(s)) * step(0.5, satur(s)));
    }
    float spread = nearBright * step(0.45, sat) * step(0.4, br) * step(0.5, SPREAD_RADIUS);

    float thrColoredDay = mix(THR_COLORED_DAY, THR_VIVID_DAY, vivid);
    float thrColored = mix(thrColoredDay, THR_COLORED_NIGHT, dark);
    float thrGrey    = mix(THR_GREY_DAY, THR_GREY_NIGHT, dark);
    float thrFire    = mix(THR_FIRE_DAY, THR_FIRE_NIGHT, dark);

    float thr = mix(thrGrey, thrColored, colored);
    thr = mix(thr, mix(THR_SPREAD_DAY, THR_SPREAD_NIGHT, dark), spread);
    thr = mix(thr, thrFire, fire);

    float soft = clamp(br - thr + KNEE, 0.0, 2.0 * KNEE);
    soft = soft * soft / (4.0 * KNEE + 1e-4);
    float contrib = max(soft, br - thr) / max(br, 1e-4);

    // Small lights are surrounded by darker pixels; big bright areas are not.
    float bright = 0.0;
    float sum = 0.0;
    for (int i = 0; i < 8; i++) {
        float p1 = peak(texture(InSampler, texCoord + DIRS[i] * px * 6.0).rgb);
        float p2 = peak(texture(InSampler, texCoord + DIRS[i] * px * 16.0).rgb);
        float p3 = peak(texture(InSampler, texCoord + DIRS[i] * px * 30.0).rgb);
        bright += step(0.7, p1) + step(0.7, p2) + step(0.7, p3);
        sum += p1 + p2 + p3;
    }
    float frac = bright / 24.0;
    float localMean = sum / 24.0;
    float small = 1.0 - smoothstep(0.25, 0.6, frac);
    float bigColored = smoothstep(0.55, 0.85, sat) * COLORED_BIG_STRENGTH;
    float weight = max(mix(BIG_AREA_STRENGTH, 1.0, small), bigColored);
    weight = max(weight, fire);

    float boost = (1.0 + EMISSIVE_BOOST * colored) * (1.0 + FIRE_BOOST * fire);

    // keep the pixel's own colour so the glow is coloured
    vec3 outAbs = c * contrib * weight * boost;

    // In the dark: anything clearly brighter than its surroundings glows (sculk, dim lights)
    float rel = br - localMean;
    float relGlow = smoothstep(0.12, 0.35, rel) * smoothstep(0.20, 0.40, br);
    vec3 outRel = c * relGlow * dark * REL_STRENGTH * (1.0 + 0.5 * EMISSIVE_BOOST * colored);

    fragColor = vec4(max(outAbs, outRel), 1.0);
}
