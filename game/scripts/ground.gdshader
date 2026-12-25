shader_type spatial;
#include "res://scripts/snow.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float a = texture(noise_tex, world.xz * 0.21).r;
	float b = texture(noise_tex, world.xz * 0.011).r;
	float c = texture(noise_tex, world.xz * 0.9).r;
	vec3 grass = mix(vec3(0.07, 0.17, 0.035), vec3(0.2, 0.32, 0.07), a * 0.6 + b * 0.4);
	vec3 dirt = mix(vec3(0.26, 0.17, 0.09), vec3(0.4, 0.29, 0.16), a);
	ALBEDO = mix(grass, dirt, smoothstep(0.56, 0.68, b)) * (0.65 + 0.7 * c);
	ROUGHNESS = 1.0;
	ALBEDO = snowed(ALBEDO, NORMAL, INV_VIEW_MATRIX, 1.0);
}
