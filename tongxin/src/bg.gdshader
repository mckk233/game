shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
uniform vec4 c_top : source_color;
uniform vec4 c_bot : source_color;
uniform vec4 win : source_color = vec4(0.0);
uniform vec2 off;
uniform vec2 rep = vec2(1.0);
void fragment() {
	vec2 uv = vec2(UV.x * rep.x + off.x, UV.y);
	vec4 t = texture(tex, uv);
	float g = smoothstep(0.25, 0.95, UV.y);
	vec3 c = mix(c_top.rgb, c_bot.rgb, g);
	vec2 q = uv * vec2(150.0, 60.0);
	vec2 id = floor(q);
	float r = fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
	vec2 f = fract(q);
	float w = step(0.955, r) * step(0.25, f.x) * step(f.x, 0.75) * step(0.2, f.y) * step(f.y, 0.8) * step(0.99, t.a) * step(UV.y, 0.82);
	ALBEDO = c + win.rgb * w * win.a * (0.7 + 0.3 * sin(TIME * 0.7 + r * 90.0));
	ALPHA = t.a * (1.0 - smoothstep(0.86, 1.0, UV.y));
}
