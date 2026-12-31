shader_type spatial;
//WET
#ifdef WET
render_mode cull_disabled, skip_vertex_transform;
#else
render_mode specular_disabled, ambient_light_disabled, diffuse_lambert, cull_disabled, skip_vertex_transform;
#include "res://scripts/matte.gdshaderinc"
#endif
// Real streets: pavement, paint, sidewalks and grass, colored by vertex. UV.x is 1 for paint, UV.y is how rough it looks.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
global uniform float wet;
global uniform float snow;
varying vec3 at;
varying float faceted;

void vertex() {
	at = VERTEX;
	// City streets have 2 as their roughness. There, a corner facing straight down has no direction of its own.
	faceted = UV.y > 1.5 && NORMAL.y < -0.9 ? 1.0 : 0.0;
	UV.y = min(UV.y, 1.0);
	// Paint sits a hair closer to the eye than what it's painted on, so the two never flicker.
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * (1.0 - 0.0025 * UV.x);
	NORMAL = MODELVIEW_NORMAL_MATRIX * NORMAL;
	NORMAL = dot(NORMAL, NORMAL) > 0.0001 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float grain = texture(noise_tex, at.xz * 0.21).r;
	float blotch = texture(noise_tex, at.xz * 0.017).r;
	float fine = texture(noise_tex, at.xz * 0.9).r;
	vec3 col = COLOR.rgb * mix(1.0, (0.72 + 0.35 * blotch + 0.2 * grain) * (0.8 + 0.4 * fine), UV.y);
	if (UV.x > 0.5) {
		col *= 0.75 + 0.3 * smoothstep(0.25, 0.6, grain);
	}
	float rough = 0.9;
	if (wet > 0.0) {
		float pool = smoothstep(0.5, 0.62, blotch * 0.75 + grain * 0.25);
		col *= mix(0.8, 0.6, pool);
		rough = mix(0.35, 0.08, pool);
	}
	col = mix(col, vec3(0.4, 0.47, 0.6) * (0.85 + 0.2 * fine), snow * (0.85 - 0.45 * grain));
	ALBEDO = col;
	ROUGHNESS = rough;
	if (faceted > 0.5) {
		vec3 side = cross(dFdx(VERTEX), dFdy(VERTEX));
		float long = length(side);
		NORMAL = long > 0.0 ? side / long : vec3(0.0, 0.0, 1.0);
		if ((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y < -0.01) {
			NORMAL = -NORMAL;
		}
	} else if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
#ifndef WET
	all_around(ALBEDO, EMISSION, NORMAL, VIEW, INV_VIEW_MATRIX, 0.028);
#endif
}
