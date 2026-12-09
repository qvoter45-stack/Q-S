#version 330
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D SceneSampler;
uniform sampler2D BloomSmallSampler;
uniform sampler2D BloomMediumSampler;
uniform sampler2D BloomLargeSampler;
uniform sampler2D StreakASampler;
uniform sampler2D StreakBSampler;

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

// Tweak these:
const float INTENSITY  = 1.4;  // overall bloom strength
const float SATURATION = 1.15; // colour richness of the glow (1.0 = unchanged)
const float STREAK     = 0.35; // diagonal light rays (0.0 = off)

void main() {
    vec4 scene = texture(SceneSampler, texCoord);

    vec3 halo = texture(BloomSmallSampler, texCoord).rgb * 0.80
              + texture(BloomMediumSampler, texCoord).rgb * 0.45
              + texture(BloomLargeSampler, texCoord).rgb * 0.35;
    vec3 rays = (texture(StreakASampler, texCoord).rgb
              +  texture(StreakBSampler, texCoord).rgb) * STREAK;

    vec3 glow = halo + rays;
    float l = dot(glow, vec3(0.2126, 0.7152, 0.0722));
    glow = max(mix(vec3(l), glow, SATURATION), vec3(0.0));

    // glow adds up to a white-hot core where it is strongest
    fragColor = vec4(scene.rgb + glow * INTENSITY, scene.a);
}
