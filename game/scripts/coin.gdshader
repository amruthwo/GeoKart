shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Coins spin and bob in the shader, so hundreds of them cost nothing to animate.
varying vec3 local;
varying vec3 facing;

void vertex() {
	local = VERTEX;
	facing = NORMAL;
	float a = TIME * 3.2 + float(INSTANCE_ID) * 0.35;
	mat2 turn = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	VERTEX.xz = turn * VERTEX.xz;
	NORMAL.xz = turn * NORMAL.xz;
	VERTEX.y += 0.08 * sin(TIME * 2.4 + float(INSTANCE_ID) * 0.35);
}

void fragment() {
	vec2 p = local.xy;
	float r = length(p) / 0.62;
	float a = atan(p.x, p.y);
	float star = cos(3.14159 / 5.0) / cos(mod(a + 3.14159 / 5.0, 6.28318 / 5.0) - 3.14159 / 5.0);
	vec3 col = mix(vec3(0.95, 0.5, 0.03), vec3(1.0, 0.72, 0.08), step(0.74, r));
	col = mix(col, vec3(1.0, 0.93, 0.5), step(r, 0.5 * star * star));
	col = mix(col, vec3(0.75, 0.36, 0.02), step(0.5, 1.0 - abs(facing.z)));
	// A glint sweeps across now and then.
	col += vec3(0.6) * smoothstep(0.12, 0.0, abs(p.x + p.y - 3.0 + fract(TIME * 0.45) * 6.0));
	ALBEDO = col;
}
