shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, diffuse_lambert, cull_disabled;
#include "res://scripts/matte.gdshaderinc"
#include "res://scripts/snow.gdshaderinc"
// Building fronts for most of the world, put together from parts. Walls lists which parts each region uses, and
// writes those in at DEFINES as constants, so a region only pays for its own.
// UV is meters along the wall and meters up from the lowest corner. Each wall is a whole number of bays.
// UV2.x is the wall height, plus 1000 for homes, which have no shops. UV2.y is 4 on roof tiles, 3 on lit signs, 2 on plain parts, 1 on flat roofs,
// otherwise minus the part buried by the slope. COLOR is the wall tone, COLOR.a a random seed.
//DEFINES

#ifndef MAIN
#define MAIN 0
#endif
#ifndef OTHER
#define OTHER 0
#endif
#ifndef OTHER_SHARE
#define OTHER_SHARE 0.0
#endif
#ifndef UPPER
#define UPPER -1
#endif
#ifndef UPPER_SHARE
#define UPPER_SHARE 1.0
#endif
#ifndef UPPER_COLOR
#define UPPER_COLOR vec3(0.300, 0.200, 0.150)
#endif
#ifndef UPPER_TINT
#define UPPER_TINT 0.0
#endif
#ifndef BAY
#define BAY 2.7
#endif
#ifndef HALF
#define HALF 0.5
#endif
#ifndef LOW
#define LOW 0.75
#endif
#ifndef HIGH
#define HIGH 2.2
#endif
#ifndef ARCH
#define ARCH 0
#endif
#ifndef COLS
#define COLS 2.0
#endif
#ifndef ROWS
#define ROWS 2.0
#endif
#ifndef ATTIC
#define ATTIC false
#endif
#ifndef DEEP
#define DEEP 0.6
#endif
#ifndef SKIP
#define SKIP 0.08
#endif
#ifndef TRIM
#define TRIM vec3(0.960, 0.950, 0.910)
#endif
#ifndef TRIM_W
#define TRIM_W 0.1
#endif
#ifndef SASH
#define SASH vec3(0.960, 0.950, 0.910)
#endif
#ifndef HOOD
#define HOOD 0.0
#endif
#ifndef QUOINS
#define QUOINS 0.0
#endif
#ifndef GRILLE
#define GRILLE 0.0
#endif
#ifndef SHUTTERS
#define SHUTTERS 0.0
#endif
#ifndef DOORS
#define DOORS 0.4
#endif
#ifndef SHOPS
#define SHOPS 0.32
#endif
#ifndef DRIVES
#define DRIVES 0.0
#endif
#ifndef GARAGES
#define GARAGES 0.0
#endif
#ifndef DOOR_ARCH
#define DOOR_ARCH 0
#endif
#ifndef PLINTH
#define PLINTH 0.0
#endif
#ifndef PLINTH_COLOR
#define PLINTH_COLOR vec3(0.6, 0.57, 0.52)
#endif
#ifndef PLINTH_MIX
#define PLINTH_MIX 0.0
#endif
#ifndef CROWN
#define CROWN 0
#endif
#ifndef ROOF
#define ROOF 0
#endif
#ifndef AGE
#define AGE 0.3
#endif
#ifndef VINES
#define VINES 0.0
#endif
#ifndef BLOOM
#define BLOOM vec3(0.88, 0.3, 0.58)
#endif
#ifndef PAINT
#define PAINT vec3[4](vec3(0.24, 0.42, 0.36), vec3(0.5, 0.26, 0.2), vec3(0.28, 0.36, 0.5), vec3(0.45, 0.32, 0.22))
#endif

uniform float night = 0.0;

const vec3 PALETTE[4] = PAINT;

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

/** A window or door from low to high: square, round or pointed at the top. */
float opening(vec2 p, float wide, float low, float high, int top, vec2 aa) {
	if (top == 0) {
		return box(p, vec2(-wide, low), vec2(wide, high), aa);
	}
	float spring = high - wide * (top == 1 ? 1.0 : 1.25);
	float d = abs(p.x) - wide;
	if (p.y > spring) {
		d = top == 1 ? length(vec2(p.x, p.y - spring)) - wide : length(vec2(abs(p.x) + wide * 0.28, p.y - spring)) - wide * 1.28;
	}
	return (1.0 - smoothstep(-aa.x, aa.x, d)) * smoothstep(low - aa.y, low + aa.y, p.y);
}

/** What the wall is made of, as a color. */
vec3 surface(int kind, vec2 p, vec3 wall, float seed) {
	float size = max(fwidth(p.x), fwidth(p.y));
	float blotch = noise(p * 0.45 + seed * 90.0) * 0.65 + noise(p * 1.7 + seed * 50.0) * 0.35;
	if (kind == 1) {   // brick
		if (wall.r < max(wall.g, wall.b) * 1.04 && min(wall.r, wall.b) < 0.75) {
			// Nobody bakes blue or green bricks.
			wall = mix(vec3(0.66, 0.36, 0.29), vec3(0.8, 0.6, 0.44), fract(seed * 47.0));
		}
		vec2 q = vec2(p.x / 0.34, p.y / 0.12);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		float near = 1.0 - smoothstep(0.02, 0.06, size);
		vec2 f = fract(q);
		vec3 brick = wall * (0.98 + near * (0.3 * hash(floor(q)) - 0.15)) * (0.92 + 0.12 * blotch);
		return mix(brick, mix(wall, vec3(0.85, 0.8, 0.72), 0.45), near * 0.7 * max(step(0.93, f.x), step(0.83, f.y)));
	}
	if (kind == 2) {   // dressed stone blocks
		vec2 q = vec2(p.x / 0.95, p.y / 0.467);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		float near = 1.0 - smoothstep(0.03, 0.12, size);
		vec2 f = fract(q);
		return wall * (0.95 + 0.07 * blotch + near * (0.1 * hash(floor(q)) - 0.05)) * (1.0 - 0.2 * near * max(step(0.97, f.x), step(0.93, f.y)));
	}
	if (kind == 3 || kind == 4) {   // boards, lying or standing
		float t = kind == 3 ? p.y / 0.2 : p.x / 0.26;
		float near = 1.0 - smoothstep(0.03, 0.1, size);
		return wall * (0.98 + near * (0.1 * hash(vec2(floor(t), 4.0)) - 0.05)) * (1.0 - 0.24 * near * smoothstep(0.78, 0.98, fract(t)));
	}
	if (kind == 5) {   // painted ceramic tiles
		vec2 f = abs(fract(p / 0.42) - 0.5);
		float near = 1.0 - smoothstep(0.04, 0.14, size);
		float figure = step(f.x + f.y, 0.36) - step(f.x + f.y, 0.2) + step(0.42, max(f.x, f.y)) * step(0.3, min(f.x, f.y));
		return mix(mix(wall, vec3(0.95), 0.3), mix(vec3(0.95, 0.95, 0.92), wall * 0.78, figure), near);
	}
	if (kind == 6) {   // hand-smoothed mud
		return wall * (0.88 + 0.2 * blotch) * (1.0 - 0.07 * noise(p * vec2(1.2, 6.0)));
	}
	if (kind == 7) {   // half-timbering
		vec2 f = vec2(fract(p.x / BAY) * BAY - BAY / 2.0, fract(p.y / 2.8) * 2.8);
		vec3 beam = vec3(0.36, 0.22, 0.15);
		float along = abs(f.x);
		float wood = max(step(BAY / 2.0 - 0.11, along), max(step(f.y, 0.13), max(step(2.67, f.y), step(abs(f.y - 0.62), 0.07))));
		float lean = hash(floor(vec2(p.x / BAY, p.y / 2.8)) + seed * 30.0);
		wood = max(wood, step(0.45, lean) * step(abs(along - (BAY / 2.0 - 0.1) + f.y * 0.24), 0.075) * step(f.y, 2.6));
		wood = max(wood, step(lean, 0.45) * step(f.y, 0.62) * step(abs(along * 0.62 - f.y), 0.07));
		return mix(mix(vec3(0.96, 0.92, 0.82), wall, 0.45) * (0.94 + 0.08 * blotch), beam, wood);
	}
	if (kind == 8) {   // concrete panels with rain streaks
		float near = 1.0 - smoothstep(0.03, 0.12, size);
		return wall * (0.93 + 0.08 * hash(vec2(floor(p.x * 3.0), 2.0))) * (1.0 - 0.16 * near * max(step(2.74, fract(p.y / 2.8) * 2.8), step(BAY - 0.05, fract(p.x / BAY) * BAY)));
	}
	if (kind == 9) {   // small glazed tiles
		vec2 q = vec2(p.x / 0.24, p.y / 0.12);
		float near = 1.0 - smoothstep(0.02, 0.06, size);
		return wall * (1.0 + near * (0.16 * hash(floor(q)) - 0.08)) * (1.0 - 0.16 * near * max(step(0.92, fract(q.x)), step(0.86, fract(q.y))));
	}
	if (kind == 10) {   // rough stone
		float course = floor(p.y / 0.27);
		vec2 q = vec2(p.x / (0.32 + 0.3 * hash(vec2(course, 3.0))) + hash(vec2(course, 9.0)) * 7.0, p.y / 0.27);
		vec2 e = abs(fract(q) - 0.5);
		float near = 1.0 - smoothstep(0.03, 0.12, size);
		vec3 stone = mix(vec3(0.76, 0.72, 0.65), wall, 0.45) * (0.95 + near * (0.28 * hash(floor(q)) - 0.14));
		return stone * (1.0 - 0.16 * near * max(smoothstep(0.4, 0.48, e.x), smoothstep(0.36, 0.46, e.y)));
	}
	if (kind == 11) {   // wavy metal sheets
		float near = 1.0 - smoothstep(0.02, 0.08, size);
		return wall * (0.95 + 0.13 * near * sin(p.x * 28.0)) * (1.0 - 0.1 * near * step(0.96, fract(p.y / 1.4)));
	}
	// Plaster, more or less weathered.
	return wall * (1.0 - 0.18 * AGE + 0.26 * AGE * blotch);
}

void fragment() {
	float seed = COLOR.a;
	vec3 wall = COLOR.rgb;
	vec3 col;
	vec3 glow = vec3(0.0);
	if (UV2.y > 3.5) {
		float near = 1.0 - smoothstep(0.15, 0.6, fwidth(UV.x * 2.6) + fwidth(UV.y * 1.8));
		vec2 q = UV * vec2(ROOF == 1 ? 3.0 : 2.4, 1.8);
		vec3 tile;
		if (ROOF == 0) {   // round clay tiles
			tile = wall * (0.74 + 0.36 * sin(fract(q.x) * 3.1416)) * (0.86 + 0.26 * hash(floor(q))) * (1.0 - 0.2 * step(0.86, fract(q.y)));
		} else if (ROOF == 1) {   // slates and shingles
			q.x += 0.5 * mod(floor(q.y), 2.0);
			tile = wall * (0.88 + 0.24 * hash(floor(q))) * (1.0 - 0.28 * max(step(0.9, fract(q.x)), step(0.84, fract(q.y))));
		} else if (ROOF == 2) {   // seamed or wavy metal
			tile = wall * (0.96 + 0.1 * sin(UV.x * 18.0)) * (0.92 + 0.12 * noise(UV * 0.8));
		} else {   // thatch
			tile = wall * (0.8 + 0.34 * noise(UV * vec2(16.0, 2.5))) * (1.0 - 0.18 * step(0.92, fract(UV.y * 0.7)));
		}
		col = mix(wall, tile, near);
	} else if (UV2.y > 1.5) {
		col = wall;
		glow = wall * wall * 0.8 * step(2.5, UV2.y);
	} else if (UV2.y > 0.5) {
		col = mix(vec3(0.58, 0.55, 0.52), wall, 0.3);
	} else {
		float y = UV.y + UV2.y;
		float tall = mod(UV2.x, 1000.0) + UV2.y;
		vec2 p = vec2(UV.x, y);
		vec2 aa = fwidth(p) * 0.7 + 0.0005;
		float far = smoothstep(0.25, 0.8, max(aa.x, aa.y));
		float detail = 1.0 - smoothstep(0.05, 0.2, max(aa.x, aa.y));
		vec2 id = floor(vec2(UV.x / BAY, y / 2.8));
		vec2 m = vec2(fract(UV.x / BAY) * BAY - BAY / 2.0, fract(y / 2.8) * 2.8);
		float half_bay = BAY / 2.0;
		vec3 paint = PALETTE[int(fract(seed * 37.0) * 3.999)];
		int kind = fract(seed * 7.3) < OTHER_SHARE ? OTHER : MAIN;
		bool changed = UPPER >= 0 && y > 2.8 && fract(seed * 17.0) < UPPER_SHARE;
		vec3 base = changed ? mix(wall, UPPER_COLOR, UPPER_TINT) : wall;
		col = changed ? surface(UPPER, p, base, seed) : surface(kind, p, wall, seed);
		vec3 bare = col;
		// Worn plaster shows what's underneath.
		if (AGE > 0.45 && !changed && kind == 0) {
			float gone = noise(p * 0.45 + seed * 90.0) * 0.65 + noise(p * 1.7 + seed * 50.0) * 0.35;
			col = mix(col, surface(10, p, mix(wall, vec3(0.75, 0.62, 0.5), 0.6), seed), smoothstep(0.86 - 0.14 * AGE, 0.89 - 0.14 * AGE, gone));
		}
		col = mix(col, PLINTH_COLOR * mix(vec3(1.0), 0.55 + 0.6 * wall, PLINTH_MIX), step(y, PLINTH));
		if (QUOINS > 0.0 && detail > 0.01) {
			// Pale blocks stacked up every second bay edge.
			float edge = abs(fract(UV.x / (BAY * 2.0) + 0.5) - 0.5) * BAY * 2.0;
			col = mix(col, TRIM * (0.94 + 0.06 * hash(vec2(floor(y / 0.42)))), QUOINS * step(edge, 0.2 + 0.14 * mod(floor(y / 0.42), 2.0)));
		}

		float roll = hash(id + floor(seed * 911.0));
		vec3 lamp = mix(vec3(1.0, 0.7, 0.34), vec3(1.0, 0.88, 0.66), hash(id * 2.3 + seed));
		vec3 glass = mix(vec3(0.13, 0.19, 0.27), vec3(0.45, 0.6, 0.7), 0.35 * hash(id * 1.7 + seed) + 0.35 * m.y / 2.8);
		if (y >= 2.8) {
			float room = step((id.y + 1.0) * 2.8, tall + 0.1) * step(SKIP, roll);
			float high = HIGH;
			float low = LOW;
			if (ATTIC && tall > 8.0 && (id.y + 2.0) * 2.8 + 0.1 > tall) {
				low = mix(LOW, HIGH, 0.3);
				high = mix(LOW, HIGH, 0.85);
			}
			float pane = opening(m, HALF, low, high, ARCH, aa);
			float edge = opening(m, HALF + TRIM_W, low - TRIM_W, high + TRIM_W, ARCH, aa);
			vec3 with = mix(col, TRIM, edge);
			// A lintel or little roof over the window, and a sill below.
			if (HOOD > 0.0) {
				with = mix(with, TRIM * 0.96, step(fract(seed * 13.0), HOOD) * box(m, vec2(-HALF - 0.2, high + TRIM_W + 0.02), vec2(HALF + 0.2, high + TRIM_W + 0.2), aa));
			}
			with = mix(with, TRIM * 0.88, box(m, vec2(-HALF - TRIM_W - 0.05, low - TRIM_W - 0.06), vec2(HALF + TRIM_W + 0.05, low - TRIM_W + 0.03), aa));
			vec2 g = vec2((m.x + HALF) / (2.0 * HALF) * COLS, (m.y - low) / (high - low) * ROWS);
			vec2 bars = step(abs(g - floor(g + 0.5)) * vec2(2.0 * HALF / COLS, (high - low) / ROWS), vec2(0.028));
			vec3 inside = mix(glass, SASH, 0.95 * detail * max(bars.x, bars.y));
			inside = mix(inside, vec3(0.1, 0.11, 0.14), 0.6 * DEEP * max(step(high - 0.2, m.y), step(m.x, -HALF + 0.11)));
			if (GRILLE > 0.0) {
				inside = mix(inside, vec3(0.2, 0.2, 0.22), step(fract(seed * 23.0), GRILLE) * detail * max(step(0.7, fract(m.x * 6.0)), step(0.92, fract(m.y * 2.2))));
			}
			float shut = 0.0;
			float leaves = step(fract(seed * 41.0), SHUTTERS);
			vec3 wood = paint * (1.0 - 0.24 * detail * step(0.62, fract(m.y * 8.0)));
			if (SHUTTERS > 0.0) {
				shut = leaves * step(roll, SKIP + 0.16);
				float leaf = box(vec2(abs(m.x), m.y), vec2(HALF + 0.05, low - 0.04), vec2(min(HALF * 2.0 + 0.03, half_bay - 0.02), high + 0.04), aa);
				with = mix(with, wood, leaf * leaves);
			}
			with = mix(with, mix(inside, wood * (1.0 - 0.3 * step(abs(m.x), 0.02)), shut), pane);
			glow += lamp * pane * step(0.5, hash(id * 3.1 + seed * 40.0)) * (1.0 - shut) * room * (1.0 - far) * (1.0 - 0.8 * max(bars.x, bars.y));
			col = mix(col, mix(with, mix(col, mix(glass, paint, 0.4 * leaves), 0.25), far), room);
			glow += lamp * 0.06 * far;
		} else {
			float pick = hash(vec2(id.x, floor(seed * 677.0)));
			if (UV2.x > 500.0 && pick > DOORS * 0.8) {
				// Homes have windows where shops would be, and some have a garage door.
				pick = pick > 1.0 - DRIVES ? DOORS + SHOPS : 2.0;
			}
			if (pick < DOORS) {
				float wide = 0.62;
				col = mix(col, TRIM * 0.97, opening(m, wide + 0.16, 0.0, 2.36, DOOR_ARCH, aa));
				vec3 wood = paint * (1.0 - 0.22 * detail * max(step(abs(abs(m.x) - 0.3), 0.02), step(abs(fract(m.y * 1.4) - 0.5), 0.04)));
				wood = mix(wood, glass, DOOR_ARCH == 0 ? box(m, vec2(-0.5, 1.95), vec2(0.5, 2.15), aa) : 0.0);
				float door = opening(m, wide, 0.0, 2.2, DOOR_ARCH, aa);
				col = mix(col, wood, door);
				glow += lamp * door * step(1.95, m.y) * 0.5;
			} else if (pick < DOORS + SHOPS) {
				float side = half_bay - 0.12;
				col = mix(col, paint * 0.95, box(m, vec2(-side, 0.0), vec2(side, 2.62), aa));
				float panes = box(m, vec2(-side + 0.14, 0.5), vec2(side - 0.14, 2.02), aa);
				vec3 inside = mix(vec3(0.24, 0.25, 0.28), vec3(0.98, 0.86, 0.62), 0.2 + 0.4 * smoothstep(0.5, 2.0, m.y));
				inside = mix(inside, 0.55 + 0.25 * cos(6.283 * (hash(floor(p * vec2(3.0, 2.5)) + seed) + vec3(0.0, 0.33, 0.67))), 0.5 * detail * step(m.y, 1.1));
				inside = mix(inside, paint * 0.95, detail * step(abs(abs(m.x) - side * 0.33), 0.03));
				col = mix(col, inside, panes);
				glow += inside * inside * vec3(1.0, 0.8, 0.5) * panes * 0.85;
			} else if (pick < DOORS + SHOPS + GARAGES + step(500.0, UV2.x) * 0.001) {
				float slats = 1.0 - 0.16 * detail * step(0.75, fract(y * 3.4));
				col = mix(col, mix(vec3(0.86, 0.85, 0.82), paint, 0.3) * slats, box(m, vec2(-half_bay + 0.16, 0.0), vec2(half_bay - 0.16, 2.2), aa));
			} else {
				float pane = opening(m, HALF, max(LOW, 0.85), min(HIGH, 2.2), ARCH, aa);
				col = mix(col, TRIM, opening(m, HALF + TRIM_W, max(LOW, 0.85) - TRIM_W, min(HIGH, 2.2) + TRIM_W, ARCH, aa));
				vec3 inside = mix(glass, SASH, detail * step(abs(m.x), 0.03));
				if (GRILLE > 0.0) {
					inside = mix(inside, vec3(0.2, 0.2, 0.22), detail * step(0.7, fract(m.x * 6.0)));
				}
				col = mix(col, inside, pane);
				glow += lamp * pane * step(0.55, roll);
			}
		}
		if (VINES > 0.0 && fract(seed * 31.0) < VINES) {
			float up = 5.8 * noise(vec2(UV.x * 0.22 + seed * 70.0, 2.0)) + 1.3 * noise(p * 1.9) - 0.9;
			vec3 bloom = mix(vec3(0.34, 0.5, 0.24) * (0.7 + 0.5 * noise(p * 7.0)), BLOOM, step(0.62, noise(p * 4.2 + 30.0)));
			float covers = step(y, up);
			col = mix(col, bloom, covers);
			glow *= 1.0 - covers;
		}
		float drop = tall - y < -0.2 ? 99.0 : tall - y;   // gables stand above the edge
		if (CROWN == 1 && drop < 0.85) {   // cornice on little blocks
			col = TRIM * (1.0 - 0.35 * detail * step(0.5, drop) * step(0.5, fract(UV.x * 1.8)));
		} else if (CROWN == 2 && drop < 0.5) {   // a plain painted edge
			col = mix(TRIM, paint, step(0.18, drop) * 0.6);
		} else if (CROWN == 3 && drop < 0.75) {   // a band of patterned tile
			vec2 f = abs(fract(vec2(UV.x, drop) / 0.375) - 0.5);
			col = mix(paint, mix(TRIM, paint * 0.5, step(f.x + f.y, 0.2)), mix(0.4, step(f.x + f.y, 0.42), detail));
		} else if (CROWN == 4 && drop < 0.34) {   // dark timber under the eaves
			col = vec3(0.38, 0.26, 0.19) * (1.0 - 0.3 * detail * step(0.6, fract(UV.x * 1.4)));
		} else if (CROWN == 5 && drop < 1.3) {   // rounded stripes, in the style of the 1930s
			col = mix(col, mix(TRIM, paint, step(0.5, fract(drop / 0.44))), 0.95);
		}
		if (y < 0.0) {
			col = vec3(0.55, 0.53, 0.49);
		}
		glow += col * col * vec3(1.0, 0.7, 0.4) * (0.1 + 0.5 * exp(-max(y, 0.0) / 3.0));
		col *= (0.85 + 0.15 * smoothstep(0.0, 3.0, y)) * (0.84 + 0.16 * smoothstep(0.2, 1.1, drop));
		col *= mix(vec3(1.0), vec3(0.48, 0.47, 0.62), night);
	}
	ALBEDO = col * col;
	ALBEDO = snowed(ALBEDO, NORMAL, INV_VIEW_MATRIX, mix(1.0, 0.3, night));
	EMISSION = glow * night;
	ROUGHNESS = 0.9;
	all_around(ALBEDO, EMISSION, NORMAL, VIEW, INV_VIEW_MATRIX, 0.028);
}
