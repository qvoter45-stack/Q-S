#version 330
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D InSampler;

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

// Selective bloom: only pixels that the terrain shader marked as glowing
// (alpha = 0.5 in the frame buffer) become a light source. Nothing else glows,
// no matter how bright it is (sky, sun, snow, leaves, flowers...).
const float SOURCE_BOOST = 1.25; // brightness of the glowing pixels fed into the blur

void main() {
    vec4 s = texture(InSampler, texCoord);
    float mark = 1.0 - smoothstep(0.03, 0.09, abs(s.a - 0.5));
    // keep the pixel's own colour so the glow is coloured
    fragColor = vec4(s.rgb * mark * SOURCE_BOOST, 1.0);
}
