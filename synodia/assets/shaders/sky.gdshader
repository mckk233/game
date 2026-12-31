shader_type sky;
render_mode use_half_res_pass;
uniform vec3 zenith : source_color = vec3(0.16, 0.34, 0.62);
uniform vec3 horizon : source_color = vec3(0.86, 0.78, 0.68);
uniform vec3 ground : source_color = vec3(0.35, 0.33, 0.28);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.94, 0.85);
uniform vec3 cloud_dark : source_color = vec3(0.5, 0.52, 0.6);
uniform float cover = 0.5;
uniform float stars = 0.0;
uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable;
void sky() {
	vec3 d = EYEDIR;
	float y = max(d.y, 0.0);
	vec3 c = mix(horizon, zenith, pow(smoothstep(0.0, 0.75, y), 0.55));
	float sd = max(dot(d, LIGHT0_DIRECTION), 0.0);
	c += LIGHT0_COLOR * (pow(sd, 6.0) * 0.12 + pow(sd, 60.0) * 0.35);
	if (stars > 0.0 && d.y > 0.0) {
		vec3 q = floor(d * 190.0);
		float h = fract(sin(dot(q, vec3(12.98, 78.2, 45.1))) * 43758.5);
		c += vec3(step(0.9975, h)) * stars * smoothstep(0.05, 0.4, y) * fract(h * 917.0);
	}
	if (d.y > 0.01) {
		vec2 u = d.xz / (d.y + 0.16) * 0.17;
		float a = texture(cloud_tex, u).r * 0.65 + texture(cloud_tex, u * 2.7 + 0.3).r * 0.35;
		float k = smoothstep(1.0 - cover, 1.0 - cover + 0.32, a);
		float b = texture(cloud_tex, u + LIGHT0_DIRECTION.xz * 0.025).r;
		vec3 cc = mix(cloud_lit, cloud_dark, clamp((b - a) * 2.0 + k * 0.55, 0.0, 1.0)) + LIGHT0_COLOR * pow(sd, 8.0) * 0.25;
		c = mix(c, cc, k * smoothstep(0.01, 0.22, d.y) * 0.9);
	}
	if (d.y < 0.0) { c = mix(horizon, ground, smoothstep(0.0, 0.12, -d.y)); }
	if (!AT_CUBEMAP_PASS) { c += LIGHT0_COLOR * smoothstep(0.99965, 0.9998, sd) * 12.0; }
	COLOR = c;
}
