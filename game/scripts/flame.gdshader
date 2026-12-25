shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
// Comic fire: licking tongues in flat color bands. UV.y runs from the exhaust to the tips.
uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float y = UV.y;
	float t = TIME;
	// The whole flame sways, more toward the tip.
	x += (noise(vec2(y * 2.2 - t * 5.0, seed)) - 0.5) * 0.9 * y;
	float lick = noise(vec2(x * 3.4 + seed * 7.0, y * 2.6 - t * 8.0)) * 0.6 + noise(vec2(x * 8.0 - seed, y * 5.0 - t * 14.0)) * 0.4;
	// Pinched at the pipe, fat in the lower third, then torn into separate tongues.
	float width = mix(0.4, 0.85, smoothstep(0.0, 0.25, y)) * (1.0 - 0.5 * y);
	float heat = 1.0 - abs(x) / width - y * 0.95 + (lick - 0.5) * (0.4 + 2.3 * y);
	// Burn out before the edge of the sheet, so the fire never looks cut off.
	heat -= 1.6 * smoothstep(0.62, 0.98, abs(UV.x * 2.0 - 1.0)) + 1.2 * smoothstep(0.75, 1.0, y);
	if (heat < 0.0) {
		discard;
	}
	vec3 col = vec3(0.02, 0.03, 0.2);
	col = mix(col, vec3(0.03, 0.2, 1.0), step(0.1, heat));
	col = mix(col, vec3(0.05, 0.75, 1.0), step(0.32, heat));
	col = mix(col, vec3(0.9, 1.0, 1.0), step(0.58, heat));
	ALBEDO = col;
	ALPHA = 1.0;
}
