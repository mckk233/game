shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 c1 : source_color;
uniform vec4 c2 : source_color;
uniform float glow = 0.0;
uniform float alpha = 0.7;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (UV.y < 0.01) VERTEX.y += sin(wp.x * 1.7 + TIME * 1.8) * 0.06 + sin(wp.x * 3.1 - TIME * 1.3) * 0.04;
}
void fragment() {
	float d = UV.y;
	float n = sin(wp.x * 2.0 + sin(wp.y * 3.0 + TIME) + TIME * 0.6) * sin(wp.y * 2.6 - TIME * 0.5 + wp.x);
	vec3 c = mix(c1.rgb, c2.rgb, clamp(d * 1.2 + n * 0.12, 0.0, 1.0));
	c += c1.rgb * smoothstep(0.035, 0.0, d) * 0.9;
	c += c1.rgb * smoothstep(0.75, 1.0, n) * (0.15 + glow);
	ALBEDO = c * (1.0 + glow);
	ALPHA = mix(alpha, min(1.0, alpha + 0.25), d);
}
