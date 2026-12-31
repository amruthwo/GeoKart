shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, diffuse_lambert, cull_disabled;
#include "res://scripts/matte.gdshaderinc"
#include "res://scripts/snow.gdshaderinc"
// Daytime building fronts. UV is meters along the wall and meters up from the lowest corner.
// UV2.x is the wall height. UV2.y is 1 on roofs, otherwise minus the part buried by the slope.
// COLOR is the wall tone, COLOR.a a random seed.

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float box(vec2 f, vec2 low, vec2 high, vec2 aa) {
	vec2 s = smoothstep(low - aa, low + aa, f) * (1.0 - smoothstep(high - aa, high + aa, f));
	return s.x * s.y;
}

void fragment() {
	float seed = COLOR.a;
	vec3 wall = COLOR.rgb;
	vec3 trim = mix(vec3(0.95, 0.93, 0.88), wall * 0.45, step(0.8, fract(seed * 23.0)));
	vec3 col;
	if (UV2.y > 1.5) {
		// Roof tiles, and other plain painted parts.
		float row = fract(UV.y * 1.8);
		col = wall * (1.0 - 0.22 * step(0.82, row) * (1.0 - smoothstep(0.1, 0.4, fwidth(UV.y * 1.8))) * step(0.01, UV.x + UV.y));
	} else if (UV2.y > 0.5) {
		col = mix(vec3(0.42, 0.4, 0.4), wall, 0.25);
	} else {
		float y = UV.y + UV2.y;
		float tall = UV2.x + UV2.y;
		float house = step(tall, 20.0);
		vec2 cell = vec2(2.1, 2.8);
		vec2 at = vec2(UV.x, y) / cell;
		vec2 id = floor(at);
		vec2 f = fract(at);
		vec2 aa = fwidth(at) + 0.0001;
		float far = smoothstep(0.4, 1.0, max(aa.x, aa.y));
		col = wall;
		// Painted boards on houses, plain concrete bands on apartment blocks.
		float board = fract(y * 3.2);
		col *= 1.0 - house * 0.14 * smoothstep(0.8, 1.0, board) * (1.0 - smoothstep(0.05, 0.25, fwidth(y)));
		col = mix(col, trim, (1.0 - far * 0.7) * step(0.94, f.y) * mix(0.5, 1.0, house));
		// Windows with a frame and a sash bar.
		vec3 glass = mix(vec3(0.05, 0.09, 0.16), vec3(0.4, 0.6, 0.78), 0.55 * f.y + 0.4 * hash(id + seed * 90.0) - 0.2);
		glass = mix(glass, vec3(1.0, 0.78, 0.42), 0.75 * step(0.86, hash(id * 1.3 + seed * 50.0)));
		float frame = box(f, vec2(0.17, 0.16), vec2(0.83, 0.86), aa);
		float pane = box(f, vec2(0.24, 0.22), vec2(0.76, 0.8), aa) * (1.0 - house * step(abs(f.y - 0.52), 0.025));
		vec3 windows = mix(mix(col, trim, frame), glass, pane);
		col = mix(windows, mix(col, vec3(0.3, 0.36, 0.44), 0.35), far);
		// Street level: garages, front doors and shops.
		if (y < 2.8) {
			float bay = floor(UV.x / 3.6);
			vec2 s = vec2(fract(UV.x / 3.6) * 3.6, y);
			float pick = hash(vec2(bay, seed * 71.0));
			vec3 base = wall * 0.72;
			float opening = box(s, vec2(0.45, 0.0), vec2(3.15, 2.25), vec2(0.03));
			vec3 door = pick < 0.5 ? trim * (0.72 + 0.2 * step(0.12, fract(s.y * 1.8)))
				: (pick < 0.75 ? mix(vec3(0.16, 0.24, 0.32), vec3(1.0, 0.82, 0.5), 0.5 * step(0.5, s.y))
				: mix(base, vec3(0.45, 0.12, 0.1), step(1.1, s.x) * step(s.x, 2.4)));
			col = mix(base, door, opening);
			// Striped awnings over the shops.
			if (pick >= 0.5 && pick < 0.75 && y > 2.0) {
				col = mix(vec3(0.95), 0.5 + 0.45 * cos(6.283 * (hash(vec2(bay, seed)) + vec3(0.0, 0.33, 0.67))), step(0.5, fract(UV.x * 1.4)));
			}
		}
		// Cornice with little blocks under it.
		if (house > 0.5 && UV.y > UV2.x - 0.85) {
			col = trim * (1.0 - 0.45 * step(UV.y, UV2.x - 0.5) * step(0.5, fract(UV.x * 1.6)));
		}
		if (y < 0.0) {
			col = vec3(0.5, 0.48, 0.46);
		}
		col *= 0.8 + 0.2 * smoothstep(0.0, 5.0, y);
	}
	ALBEDO = col * col;
	ALBEDO = snowed(ALBEDO, NORMAL, INV_VIEW_MATRIX, 1.0);
	ROUGHNESS = 0.85;
	all_around(ALBEDO, EMISSION, NORMAL, VIEW, INV_VIEW_MATRIX, 0.028);
}
