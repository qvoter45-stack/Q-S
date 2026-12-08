#version 330

uniform sampler2D SceneSampler;
uniform sampler2D BloomSampler;

layout(std140) uniform CompositeConfig {
    float Intensity;
};

in vec2 texCoord;
out vec4 fragColor;

void main() {
    vec3 scene = texture(SceneSampler, texCoord).rgb;
    vec3 bloom = texture(BloomSampler, texCoord).rgb;
    fragColor = vec4(scene + bloom * Intensity, 1.0);
}
