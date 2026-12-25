shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never, fog_disabled;
uniform vec3 color : source_color = vec3(0.6, 0.7, 1.0);

void fragment() {
	float rim = pow(abs(dot(NORMAL, VIEW)), 1.6);
	ALBEDO = color * rim * UV.y * UV.y * 0.55;
}
