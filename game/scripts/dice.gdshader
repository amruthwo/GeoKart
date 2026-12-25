shader_type spatial;
// Casino dice with rounded pips, drawn from the box's own coordinates.
uniform vec3 color : source_color = vec3(0.85, 0.04, 0.08);
uniform float size = 1.0;
varying vec3 at;
varying vec3 side;

void vertex() {
	at = VERTEX / size * 2.0;
	side = NORMAL;
}

float pip(vec2 p, vec2 c) {
	return 1.0 - smoothstep(0.17, 0.2, length(p - c));
}

void fragment() {
	vec3 n = abs(side);
	vec2 p = n.x > 0.5 ? at.yz : (n.y > 0.5 ? at.xz : at.xy);
	float s = dot(side, vec3(1.0));
	int count = n.x > 0.5 ? (s > 0.0 ? 1 : 6) : (n.y > 0.5 ? (s > 0.0 ? 5 : 2) : (s > 0.0 ? 3 : 4));
	float dots = 0.0;
	if (count % 2 == 1) dots += pip(p, vec2(0.0));
	if (count > 1) dots += pip(p, vec2(0.52)) + pip(p, vec2(-0.52));
	if (count > 3) dots += pip(p, vec2(0.52, -0.52)) + pip(p, vec2(-0.52, 0.52));
	if (count == 6) dots += pip(p, vec2(0.52, 0.0)) + pip(p, vec2(-0.52, 0.0));
	ALBEDO = mix(color, vec3(1.0), min(dots, 1.0));
	EMISSION = ALBEDO * 0.45;
	ROUGHNESS = 0.3;
}
