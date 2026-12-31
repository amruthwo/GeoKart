shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, diffuse_lambert, cull_disabled;
#include "res://scripts/matte.gdshaderinc"
#include "res://scripts/snow.gdshaderinc"
// Japanese fronts. Low ones are wooden townhouses or plain modern houses, taller ones are apartments with
// balconies, tiled shop buildings, or offices with bands of glass. CustomView._japan_kind picks the same way.
// UV is meters along the wall and meters up. Each wall is a whole number of 2.6 m bays. The rest is as in
// provence.gdshader.

uniform float night = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float box(vec2 p, vec2 low, vec2 high, vec2 aa) {
	vec2 s = smoothstep(low - aa, low + aa, p) * (1.0 - smoothstep(high - aa, high + aa, p));
	return s.x * s.y;
}

void fragment() {
	float seed = COLOR.a;
	vec3 wall = COLOR.rgb;
	vec3 col;
	vec3 glow = vec3(0.0);
	if (UV2.y > 3.5) {
		// Glazed tiles in waves, with pale courses between them.
		float near = 1.0 - smoothstep(0.15, 0.6, fwidth(UV.x * 3.2) + fwidth(UV.y * 2.4));
		col = wall * mix(1.0, (0.76 + 0.42 * pow(0.5 + 0.5 * sin(UV.x * 20.1), 2.0)) * (1.0 - 0.25 * step(0.84, fract(UV.y * 2.4))), near);
	} else if (UV2.y > 1.5) {
		col = wall;
		glow = wall * wall * 0.8 * step(2.5, UV2.y);   // lit signs
	} else if (UV2.y > 0.5) {
		col = vec3(0.6, 0.62, 0.62);
	} else {
		float y = UV.y + UV2.y;
		float tall = UV2.x + UV2.y;
		vec2 aa = fwidth(vec2(UV.x, y)) * 0.7 + 0.0005;
		float far = smoothstep(0.25, 0.8, max(aa.x, aa.y));
		float fine = 1.0 - smoothstep(0.03, 0.14, max(aa.x, aa.y));
		vec2 id = floor(vec2(UV.x / 2.6, y / 2.8));
		vec2 m = vec2(fract(UV.x / 2.6) * 2.6 - 1.3, fract(y / 2.8) * 2.8);
		int kind = tall < 9.6 ? (seed < 0.5 ? 0 : 1) : (seed < 0.45 ? 2 : (seed < 0.8 ? 3 : 4));
		float roll = hash(id + floor(seed * 911.0));
		float room = step((id.y + 1.0) * 2.8, tall + 0.1);
		// Calm colors: whites, greys, beiges and browns.
		wall = mix(wall, vec3(dot(wall, vec3(0.3, 0.6, 0.1))), 0.4);
		vec3 wood = mix(vec3(0.34, 0.23, 0.17), vec3(0.5, 0.36, 0.25), fract(seed * 19.0));
		vec3 metal = mix(vec3(0.72, 0.75, 0.78), vec3(0.3, 0.27, 0.26), step(0.6, fract(seed * 11.0)));
		vec3 pale_glass = mix(vec3(0.36, 0.47, 0.54), vec3(0.74, 0.79, 0.79), 0.8 * roll);
		vec3 lamp = mix(vec3(1.0, 0.8, 0.5), vec3(0.85, 0.95, 1.0), step(0.6, hash(id * 2.3 + seed)));
		float lit = step(0.5, hash(id * 3.1 + seed * 40.0));
		if (kind == 0) {
			// Plaster panels between dark posts, over a ground floor of fine wooden lattice.
			vec3 plaster = mix(vec3(0.94, 0.9, 0.8), wall, 0.2);
			float post = max(step(1.21, abs(m.x)), max(step(m.y, 0.14), step(2.66, m.y)));
			if (y > 2.8) {
				col = mix(plaster, wood, post);
				float slot = box(m, vec2(-0.95, 0.75), vec2(0.95, 1.95), aa) * room;
				float bars = step(0.5, fract(m.x * 7.0));
				vec3 screen = mix(vec3(0.9, 0.84, 0.68), wood, mix(0.45, bars, fine));
				col = mix(col, mix(screen, mix(plaster, wood, 0.4), far), slot);
				glow += vec3(1.0, 0.72, 0.36) * slot * lit * mix(0.5, 1.0 - bars, fine);
			} else {
				float door = step(0.62, hash(vec2(id.x, floor(seed * 677.0))));
				float bars = mix(0.45, step(0.45, fract(m.x * mix(8.0, 2.0, door))), fine);
				vec3 paper = mix(vec3(0.2, 0.16, 0.14), vec3(0.88, 0.83, 0.7), door);
				float slot = box(m, vec2(-1.15, 0.3), vec2(1.15, 2.2), aa);
				col = mix(wood, mix(paper, wood * 1.15, bars), slot);
				col = mix(col, vec3(0.62, 0.6, 0.56), step(y, 0.28));
				glow += vec3(1.0, 0.7, 0.34) * slot * (1.0 - bars) * mix(0.35, 0.9, door);
			}
		} else {
			if (kind == 1) {
				// Smooth siding with thin joints, darker downstairs on some.
				col = wall * mix(1.0, 0.8, step(y, 2.8) * step(0.5, fract(seed * 5.0)));
				col *= 1.0 - 0.12 * fine * step(0.94, fract(y * 2.2));
			} else if (kind == 3) {
				// Small glazed wall tiles.
				vec3 glaze = fract(seed * 43.0) < 0.35 ? vec3(0.66, 0.46, 0.35) : wall;
				vec2 q = vec2(UV.x / 0.24 + 0.5 * mod(floor(y / 0.1), 2.0), y / 0.1);
				float small = 1.0 - smoothstep(0.15, 0.5, fwidth(q.y));
				col = glaze * (1.0 + small * (0.16 * hash(floor(q)) - 0.08));
				col = mix(col, glaze * 0.82, small * max(step(0.93, fract(q.x)), step(0.86, fract(q.y))));
			} else {
				// Concrete with rain streaks.
				col = wall * (0.94 + 0.06 * hash(vec2(floor(UV.x * 3.0), 2.0)) * smoothstep(0.0, tall, y));
				col *= 1.0 - 0.14 * (1.0 - far) * step(2.68, m.y);
			}
			if (y > 2.8) {
				// Sliding windows: two panes in a thin metal frame, one in front of the other.
				vec2 low = kind == 2 ? vec2(-1.1, 0.12) : vec2(-0.86, 0.85);
				vec2 high = kind == 2 ? vec2(1.1, 2.2) : vec2(0.86, 2.1);
				float skip = kind == 2 || kind == 4 ? 0.0 : step(roll, 0.16);
				if (kind == 4) {
					low = vec2(-1.4, 0.8);
					high = vec2(1.4, 2.3);
				}
				float frame = box(m, low - 0.07, high + 0.07, aa);
				float pane = box(m, low, high, aa);
				float bar = kind == 4 ? step(abs(abs(m.x) - 1.3), 0.04) + step(abs(m.x), 0.03) : step(abs(m.x), 0.045);
				vec3 glass = kind == 4 ? mix(vec3(0.24, 0.4, 0.5), vec3(0.55, 0.74, 0.82), m.y / 2.8) : pale_glass;
				glass *= 1.0 - 0.14 * step(0.0, m.x);
				// Curtains drawn across part of the room.
				float curtain = step(0.35, roll) * step(m.x, mix(-0.9, 0.9, fract(roll * 7.0)));
				glass = mix(glass, vec3(0.93, 0.9, 0.82), 0.75 * curtain * (kind == 4 ? 0.0 : 1.0));
				vec3 with = mix(mix(col, metal, frame), mix(glass, metal, clamp(bar, 0.0, 1.0)), pane);
				float shown = room * (1.0 - skip);
				col = mix(col, mix(with, mix(col, glass, 0.4), far), shown);
				glow += lamp * pane * lit * shown * (1.0 - far) * (1.0 - 0.7 * clamp(bar, 0.0, 1.0)) + lamp * 0.07 * far;
			} else {
				float pick = hash(vec2(id.x, floor(seed * 677.0)));
				float slot = box(m, vec2(-1.18, 0.0), vec2(1.18, 2.35), aa);
				if (kind == 1 || pick < 0.3) {
					// Roller shutters and carports.
					float slats = mix(0.93, 1.0 - 0.16 * step(0.7, fract(y * 7.0)), fine);
					vec3 shutter = mix(vec3(0.74, 0.76, 0.76), vec3(0.58, 0.66, 0.68), step(0.5, fract(pick * 9.0)));
					if (kind == 1 && pick > 0.5) {
						slot = box(m, vec2(-0.86, 0.85), vec2(0.86, 2.1), aa);
						col = mix(mix(col, metal, box(m, vec2(-0.93, 0.78), vec2(0.93, 2.17), aa)), pale_glass, slot);
						glow += lamp * slot * lit;
					} else {
						col = mix(col, shutter * slats, slot);
					}
				} else {
					// Bright shops, glazed from the pavement up, full of small goods.
					vec3 goods = 0.72 + 0.16 * cos(6.283 * (hash(floor(vec2(UV.x * 5.0, y * 3.0)) + seed) + vec3(0.0, 0.33, 0.67)));
					vec3 inside = mix(vec3(0.9, 0.92, 0.88), goods, 0.75 * fine * step(0.35, fract(y * 3.0)) * step(y, 1.5));
					inside = mix(inside, metal, step(abs(m.x), 0.035));
					col = mix(col * 0.9, inside, slot);
					glow += inside * inside * slot * 0.6;
				}
				glow += col * 0.12;
			}
			// A plain metal edge along flat roofs.
			if (kind > 1 && UV.y > UV2.x - 0.28) {
				col = metal * 0.95;
			}
		}
		if (y < 0.0) {
			col = vec3(0.56, 0.56, 0.55);
		}
		col *= 0.88 + 0.12 * smoothstep(0.0, 3.0, y);
		col *= mix(vec3(1.0), vec3(0.45, 0.46, 0.62), night);
	}
	ALBEDO = col * col;
	ALBEDO = snowed(ALBEDO, NORMAL, INV_VIEW_MATRIX, mix(1.0, 0.3, night));
	EMISSION = glow * night * 0.9;
	ROUGHNESS = 0.75;
	all_around(ALBEDO, EMISSION, NORMAL, VIEW, INV_VIEW_MATRIX, 0.028);
}
