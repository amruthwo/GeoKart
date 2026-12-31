shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, diffuse_lambert, cull_disabled;
#include "res://scripts/matte.gdshaderinc"
#include "res://scripts/snow.gdshaderinc"
// Side streets, drawn by SideRoads. UV.x is meters from the middle, UV.y meters along, UV2.x half the width.
// UV2.y says what this is: 0 a street in town, 1 concrete (UV.y is height), 2 a country road,
// 3 and 4 junctions of either, 5 a crossing with a stop line.
uniform float night = 0.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	int kind = int(UV2.y + 0.5);
	float edge = UV2.x - abs(UV.x);
	float soft = fwidth(UV.x) + 0.01;
	float blotch = texture(noise_tex, spot.xz * 0.02).r;
	vec3 col = vec3(0.33, 0.33, 0.365) * (0.86 + 0.28 * blotch);
	vec3 line = vec3(0.92, 0.9, 0.82);
	if (kind == 1) {
		// A pale cap, a shadow line under it, and joints between the panels below.
		col = vec3(0.64, 0.62, 0.6) * (0.92 + 0.16 * blotch);
		col *= mix(1.0, 0.72, smoothstep(-0.05, -0.12, UV.y));
		col *= 1.0 - 0.25 * step(UV.y, -1.05) * step(fract(UV.y * 0.7), 0.06);
		col = mix(col, vec3(0.8, 0.78, 0.74), smoothstep(0.6, 0.66, UV.y));
	} else if (kind == 5) {
		float bars = step(0.5, fract(UV.x * 0.8)) * step(0.35, UV.y) * step(UV.y, 2.35);
		float stop = step(2.95, UV.y) * step(UV.y, 3.35) * step(0.25, UV.x);
		if (max(bars, stop) < 0.5 || edge < 0.8) {
			discard;
		}
		col = line * (0.85 + 0.2 * blotch);
	} else {
		bool town = kind == 0 || kind == 3;
		if (town) {
			// A gutter, then the sidewalk.
			col *= mix(0.78, 1.0, smoothstep(0.95, 1.3, edge));
			col = mix(vec3(0.62, 0.6, 0.57), col, smoothstep(0.9 - soft, 0.9 + soft, edge));
		} else {
			// Asphalt that crumbles into gravel.
			col = mix(vec3(0.52, 0.47, 0.4), col, smoothstep(0.1, 0.5, edge + (blotch - 0.5) * 0.7));
		}
		if (kind == 0 || kind == 2) {
			if (UV2.x > 2.4) {
				col = mix(col, line, step(fract(UV.y / 6.0), 0.5) * (1.0 - smoothstep(0.1, 0.1 + soft, abs(UV.x))));
			}
			if (UV2.x > 3.2) {
				col = mix(col, line, 0.8 * (1.0 - smoothstep(0.07, 0.07 + soft, abs(edge - 1.4))));
			}
		}
	}
	ALBEDO = col * col * mix(1.0, 0.45, night);
	ALBEDO = snowed(ALBEDO, NORMAL, INV_VIEW_MATRIX, mix(1.0, 0.3, night));
	ROUGHNESS = 0.92;
	all_around(ALBEDO, EMISSION, NORMAL, VIEW, INV_VIEW_MATRIX, 0.028);
}
