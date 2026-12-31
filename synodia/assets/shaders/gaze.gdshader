shader_type spatial;
// 石化之眼贴地的目光
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform vec2 dir = vec2(1.0, 0.0);
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float s = dot(wp.xz, dir);
	float n = texture(mask_tex, vec2(s * 0.12 - TIME * 0.35, wp.y * 0.4 + dot(wp.xz, dir.yx) * 0.3)).r;
	float k = 0.5 + 0.5 * sin(s * 5.0 - TIME * 7.0);
	ALBEDO = vec3(1.0, 0.24, 0.03) * (0.9 + 1.2 * n * k);
	ALPHA = 0.1 + 0.26 * n * n + 0.1 * k * n;
}
