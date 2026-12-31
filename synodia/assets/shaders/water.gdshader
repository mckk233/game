shader_type spatial;
uniform vec3 deep : source_color = vec3(0.02, 0.09, 0.11);
uniform vec3 shallow : source_color = vec3(0.06, 0.22, 0.22);
uniform float scale = 0.18;
uniform float rough = 0.06;
uniform sampler2D n_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 u = wp.xz * scale;
	vec3 a = texture(n_tex, u + TIME * vec2(0.021, 0.013)).xyz * 2.0 - 1.0;
	vec3 b = texture(n_tex, u * 2.3 - TIME * vec2(0.017, 0.029)).xyz * 2.0 - 1.0;
	vec3 n = normalize(vec3(a.x + b.x, 5.0, a.y + b.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(shallow, deep, 0.35 + 0.65 * f);
	ROUGHNESS = rough;
	SPECULAR = 0.7;
	METALLIC = 0.0;
}
