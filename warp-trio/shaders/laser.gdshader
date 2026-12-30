shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.1, 0.1, 1.0);
void fragment() {
	float d = abs(UV.x - 0.5) * 2.0;
	float core = smoothstep(0.28, 0.0, d);
	float halo = pow(1.0 - d, 2.5);
	float fl = 0.88 + 0.12 * sin(TIME * 45.0 + UV.y * 30.0);
	ALBEDO = (col.rgb * halo * 0.65 + mix(col.rgb, vec3(1.0), 0.65) * core * 0.9) * fl;
}
