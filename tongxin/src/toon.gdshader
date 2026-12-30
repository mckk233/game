shader_type spatial;
render_mode cull_back, specular_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float rim = 0.35;
varying float em;
void vertex() { em = 1.0 - COLOR.a; }
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * tint.rgb;
	ALBEDO = mix(c, vec3(1.0), flash.a * 0.6);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = c * em * 3.2 + flash.rgb * flash.a * 0.8 + c * f * rim;
	ROUGHNESS = 1.0;
}
void light() {
	float w = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float d = smoothstep(0.28, 0.62, w) * 0.65 + w * 0.35;
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR * 0.42;
}
