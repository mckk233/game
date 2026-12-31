shader_type spatial;
// 能量屏障：门（gate）与紫幕（veil）
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform vec3 col : source_color = vec3(0.3, 0.75, 1.0);
uniform float open = 0.0;      // 0 关闭 .. 1 消散
uniform float style = 0.0;     // 0 = 栅格屏障 1 = 垂落帷幕
uniform float strength = 1.0;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = mat3(MODEL_MATRIX) * NORMAL;
}
void fragment() {
	vec2 u = vec2(abs(wn.x) > abs(wn.z) ? wp.z : wp.x, wp.y);
	float n = texture(mask_tex, u * 0.13 + vec2(0.0, TIME * 0.05)).r;
	float a;
	float hot = 0.0;
	if (style < 0.5) {
		vec2 g = abs(fract(u * 2.0) - 0.5);
		float line = smoothstep(0.46, 0.495, max(g.x, g.y));
		float scan = pow(0.5 + 0.5 * sin(u.y * 7.0 - TIME * 2.6 + n * 6.0), 10.0);
		a = 0.13 + 0.4 * line + 0.3 * scan * n + 0.16 * smoothstep(0.55, 0.9, n);
		hot = 0.7 * line + scan * n;
	} else {
		float f = texture(mask_tex, vec2(u.x * 0.9, u.y * 0.05 + TIME * 0.11)).g;
		float f2 = texture(mask_tex, vec2(u.x * 0.31 + 0.3, u.y * 0.03 + TIME * 0.07)).r;
		a = 0.1 + 0.42 * pow(f, 2.2) * f2 + 0.12 * f2 * f2;
		hot = pow(f, 3.0) * f2;
	}
	// 镜头贴近或钻进紫幕时变淡，别挡住视线
	float near = style < 0.5 ? 1.0 : mix(0.22, 1.0, smoothstep(2.0, 7.0, length(VERTEX)));
	float dis = smoothstep(open * 1.25 - 0.2, open * 1.25, n + 0.02);
	float edge = open > 0.01 && open < 0.99 ? smoothstep(0.0, 0.2, dis) * (1.0 - dis) * 4.0 : 0.0;
	ALBEDO = col * (1.0 + 1.6 * hot + 2.0 * edge);
	ALPHA = clamp((a * dis + edge * 0.6) * strength * near, 0.0, 1.0);
}
