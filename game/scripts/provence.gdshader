shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, diffuse_lambert, cull_disabled;
#include "res://scripts/matte.gdshaderinc"
#include "res://scripts/snow.gdshaderinc"
// Southern French fronts: rough plaster or stone, narrow deep-set windows, wooden shutters and very little trim.
// UV is meters along the wall and meters up from the lowest corner. Each wall is a whole number of 2.9 m bays.
// UV2.x is the wall height. UV2.y is 4 on roof tiles, 2 on plain parts, 1 on flat roofs, otherwise minus the
// part buried by the slope. COLOR is the wall tone, COLOR.a a random seed.

uniform float night = 0.0;

const vec3 PAINT[6] = { vec3(0.42, 0.56, 0.68), vec3(0.46, 0.6, 0.5), vec3(0.62, 0.68, 0.7), vec3(0.3, 0.48, 0.46), vec3(0.6, 0.27, 0.25), vec3(0.62, 0.56, 0.74) };

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float box(vec2 p, vec2 low, vec2 high, vec2 aa) {
	vec2 s = smoothstep(low - aa, low + aa, p) * (1.0 - smoothstep(high - aa, high + aa, p));
	return s.x * s.y;
}

/** An opening with a round top. */
float arch(vec2 p, float half_width, float spring, float aa) {
	float d = p.y < spring ? abs(p.x) - half_width : length(vec2(p.x, p.y - spring)) - half_width;
	return 1.0 - smoothstep(-aa, aa, d);
}

void fragment() {
	float seed = COLOR.a;
	vec3 wall = COLOR.rgb;
	vec3 col;
	vec3 glow = vec3(0.0);
	if (UV2.y > 3.5) {
		// Round clay tiles running down the slope, no two quite the same color.
		float near = 1.0 - smoothstep(0.15, 0.6, fwidth(UV.x * 2.6) + fwidth(UV.y * 1.6));
		vec2 tile = floor(UV * vec2(2.6, 1.6));
		col = wall * mix(1.0, (0.72 + 0.4 * sin(fract(UV.x * 2.6) * 3.1416)) * (0.84 + 0.3 * hash(tile)) * (1.0 - 0.2 * step(0.86, fract(UV.y * 1.6))), near);
	} else if (UV2.y > 1.5) {
		col = wall;
	} else if (UV2.y > 0.5) {
		col = mix(vec3(0.62, 0.52, 0.45), wall, 0.3);
	} else {
		float y = UV.y + UV2.y;
		float tall = UV2.x + UV2.y;
		vec2 aa = fwidth(vec2(UV.x, y)) * 0.7 + 0.0005;
		float far = smoothstep(0.25, 0.8, max(aa.x, aa.y));
		vec2 id = floor(vec2(UV.x / 2.9, y / 2.8));
		vec2 m = vec2(fract(UV.x / 2.9) * 2.9 - 1.45, fract(y / 2.8) * 2.8);
		vec3 paint = PAINT[int(fract(seed * 37.0) * 5.999)];
		vec3 pale = vec3(0.93, 0.87, 0.76);
		float blotch = noise(vec2(UV.x, y) * 0.45 + seed * 90.0) * 0.65 + noise(vec2(UV.x, y) * 1.7 + seed * 50.0) * 0.35;

		// Rubble stone in uneven courses.
		float course = floor(y / 0.27);
		vec2 q = vec2(UV.x / (0.32 + 0.3 * hash(vec2(course, 3.0))) + hash(vec2(course, 9.0)) * 7.0, y / 0.27);
		vec2 e = abs(fract(q) - 0.5);
		float detail = 1.0 - smoothstep(0.12, 0.45, fwidth(q.y));
		vec3 stone = mix(vec3(0.88, 0.81, 0.69), wall, 0.18) * (0.93 + detail * (0.2 * hash(floor(q)) - 0.12));
		stone = mix(stone, vec3(0.79, 0.71, 0.6), 0.8 * detail * max(smoothstep(0.4, 0.48, e.x), smoothstep(0.36, 0.46, e.y)));
		// Sun-faded plaster that has come away here and there.
		col = wall * (0.87 + 0.22 * blotch);
		col = mix(col, stone, smoothstep(0.72, 0.75, blotch));
		col = mix(col, vec3(0.62, 0.54, 0.45), 0.4 * smoothstep(1.6, 0.0, y + blotch * 1.4));
		if (fract(seed * 7.3) < 0.25) {
			col = stone;
		}

		float roll = hash(id + floor(seed * 911.0));
		if (y >= 2.8) {
			float room = step((id.y + 1.0) * 2.8, tall + 0.1) * step(0.1, roll);
			// The top floor has small, nearly square windows.
			float attic = step(tall, (id.y + 2.0) * 2.8 + 0.1) * step(8.0, tall);
			float low = mix(0.62, 0.95, attic);
			float high = mix(2.3, 1.95, attic);
			float half_width = 0.46;
			float open = step(0.3, roll);
			float pane = box(m, vec2(-half_width, low), vec2(half_width, high), aa);
			float edge = box(m, vec2(-half_width - 0.1, low - 0.13), vec2(half_width + 0.1, high + 0.12), aa);
			// Shadow from the thick wall falls on the top and one side of the glass.
			float deep = max(step(high - 0.24, m.y), step(m.x, -half_width + 0.13));
			vec3 glass = mix(vec3(0.13, 0.19, 0.25), vec3(0.42, 0.55, 0.62), 0.5 * hash(id * 1.7 + seed));
			glass = mix(glass, pale, 0.85 * detail * max(1.0 - step(0.035, abs(m.x)), 1.0 - step(0.03, abs(m.y - mix(low, high, 0.55)))));
			glass = mix(glass, vec3(0.1, 0.1, 0.12), 0.75 * deep);
			float leaf = box(vec2(abs(m.x), m.y), vec2(half_width + 0.07, low - 0.03), vec2(half_width + 0.57, high + 0.03), aa);
			vec3 wood = paint * (0.92 + 0.14 * hash(id + 5.0));
			float slats = 1.0 - smoothstep(0.1, 0.4, fwidth(y * 8.0));
			wood *= 1.0 - 0.26 * slats * step(0.62, fract(m.y * 8.0));
			wood *= 1.0 - 0.3 * detail * step(abs(m.x), 0.02);
			vec3 with = mix(col, pale * 0.97, edge);
			with = mix(with, mix(wood, glass, open), pane);
			with = mix(with, wood, leaf * open);
			float lit = open * step(0.5, hash(id * 3.1 + seed * 40.0));
			glow += vec3(1.0, 0.68, 0.32) * pane * lit * (1.0 - 0.6 * deep) * room * (1.0 - far);
			vec3 average = mix(col, paint * 0.8, 0.2);
			col = mix(col, mix(with, average, far), room);
			glow += vec3(1.0, 0.68, 0.32) * 0.06 * far;
		} else {
			// Arched wooden doors, little shopfronts, and shuttered windows.
			float pick = hash(vec2(id.x, floor(seed * 677.0)));
			if (pick < 0.42) {
				float door = arch(m, 0.78, 1.45, aa.x);
				col = mix(col, vec3(0.88, 0.79, 0.64), arch(m, 1.0, 1.45, aa.x));
				vec3 wood = mix(vec3(0.5, 0.33, 0.21), paint * 0.85, step(0.2, pick));
				wood *= 1.0 - 0.3 * detail * step(0.86, fract(m.x * 4.5));
				wood *= 1.0 - 0.4 * step(abs(m.x), 0.02) - 0.35 * step(2.0, m.y);
				col = mix(col, wood, door);
			} else if (pick < 0.72) {
				col = mix(col, paint * 0.9, box(m, vec2(-1.25, 0.0), vec2(1.25, 2.55), aa));
				float panes = box(vec2(abs(m.x), m.y), vec2(0.06, 0.6), vec2(1.1, 1.95), aa);
				vec3 inside = mix(vec3(0.3, 0.26, 0.22), vec3(0.98, 0.83, 0.55), 0.2 + 0.35 * smoothstep(0.6, 1.95, m.y));
				inside = mix(inside, paint * 0.9, detail * step(abs(abs(m.x) - 0.58), 0.03));
				col = mix(col, inside, panes);
				glow += vec3(1.0, 0.72, 0.38) * panes * 0.9;
			} else {
				float pane = box(m, vec2(-0.5, 0.95), vec2(0.5, 2.2), aa);
				float leaf = box(vec2(abs(m.x), m.y), vec2(0.57, 0.92), vec2(1.1, 2.23), aa);
				vec3 wood = paint * (1.0 - 0.26 * detail * step(0.62, fract(m.y * 8.0)));
				col = mix(col, pale, box(m, vec2(-0.6, 0.82), vec2(0.6, 2.32), aa));
				col = mix(col, vec3(0.15, 0.18, 0.22), pane);
				col = mix(col, wood, leaf);
			}
		}
		// Some fronts have a climber in flower.
		if (fract(seed * 31.0) < 0.28) {
			float up = 5.8 * noise(vec2(UV.x * 0.22 + seed * 70.0, 2.0)) + 1.3 * noise(vec2(UV.x, y) * 1.9) - 0.9;
			float leaves = noise(vec2(UV.x, y) * 7.0);
			vec3 bloom = mix(vec3(0.36, 0.5, 0.24) * (0.7 + 0.5 * leaves), vec3(0.88, 0.3, 0.58), step(0.62, noise(vec2(UV.x, y) * 4.2 + 30.0)));
			float covers = step(y, up);
			col = mix(col, bloom, covers);
			glow *= 1.0 - covers;
		}
		// Two rows of tiles set into the wall under the roof, instead of a cornice.
		float drop = tall - y;
		if (drop < 0.56 && drop > 0.0) {
			vec2 s = vec2(fract(UV.x / 0.29 + 0.5 * step(0.28, drop)) - 0.5, fract(drop / 0.28));
			float cup = step(length(vec2(s.x, (1.0 - s.y) * 0.95)), 0.42);
			float close = 1.0 - smoothstep(0.1, 0.4, fwidth(UV.x / 0.29));
			col = mix(vec3(0.76, 0.55, 0.42), mix(vec3(0.88, 0.6, 0.44), vec3(0.45, 0.28, 0.22), cup), close);
		}
		if (y < 0.0) {
			col = vec3(0.58, 0.52, 0.44);
		}
		// Street lamps wash warm light up the walls at night.
		glow += col * col * vec3(1.0, 0.66, 0.34) * (0.12 + 0.6 * exp(-max(y, 0.0) / 3.0));
		// Eaves shade the top, dust the bottom.
		col *= (0.84 + 0.16 * smoothstep(0.0, 3.0, y)) * (0.8 + 0.2 * smoothstep(0.4, 1.3, drop));
		col *= mix(vec3(1.0), vec3(0.5, 0.48, 0.62), night);
	}
	ALBEDO = col * col;
	ALBEDO = snowed(ALBEDO, NORMAL, INV_VIEW_MATRIX, mix(1.0, 0.3, night));
	EMISSION = glow * night;
	ROUGHNESS = 0.95;
	all_around(ALBEDO, EMISSION, NORMAL, VIEW, INV_VIEW_MATRIX, 0.028);
}
