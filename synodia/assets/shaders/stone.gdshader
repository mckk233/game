shader_type spatial;
// 世界坐标三平面石材：大理石 / 混凝土 / 金属 / 土地 共用
uniform vec3 base : source_color = vec3(0.82, 0.78, 0.7);
uniform vec3 dark : source_color = vec3(0.45, 0.4, 0.34);
uniform vec3 vein : source_color = vec3(0.4, 0.38, 0.36);
uniform float vein_amt = 0.35;
uniform float wear_amt = 0.6;
uniform float rough_lo = 0.45;
uniform float rough_hi = 0.85;
uniform float metal = 0.0;
uniform float scale = 0.22;
uniform float normal_amt = 0.8;
uniform vec2 joint = vec2(0.0);      // 砌缝尺寸（米），0 = 无
uniform float joint_amt = 0.6;
uniform float grime = 0.5;           // 靠近地面的泥渍
uniform vec3 moss : source_color = vec3(0.25, 0.3, 0.14);
uniform float moss_amt = 0.0;
uniform float glow_line = 0.0;       // 现代墙体的嵌入灯带高度；0 = 无
uniform vec3 glow_col : source_color = vec3(1.0, 0.8, 0.5);
uniform sampler2D mask_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
varying vec3 wn;
varying vec3 tint;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 o = floor(MODEL_MATRIX[3].xyz * 0.5 + 0.25);
	float h = fract(sin(dot(o, vec3(12.99, 78.23, 37.72))) * 43758.55);
	tint = vec3(0.93 + 0.1 * h) * mix(vec3(1.0), vec3(1.03, 1.0, 0.95), fract(h * 7.3));
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 1.0, 0.0);
}


void fragment() {
	vec3 w = pow(abs(wn), vec3(6.0));
	w /= w.x + w.y + w.z;
	vec3 p = wp * scale;
	vec4 m = texture(mask_tex, p.zy) * w.x + texture(mask_tex, p.xz + 0.37) * w.y + texture(mask_tex, p.xy + 0.71) * w.z;
	vec4 md = texture(mask_tex, p.zy * 4.3) * w.x + texture(mask_tex, p.xz * 4.3) * w.y + texture(mask_tex, p.xy * 4.3) * w.z;
	vec3 nx = texture(n_tex, p.zy * 2.0).xyz * 2.0 - 1.0;
	vec3 ny = texture(n_tex, p.xz * 2.0 + 0.37).xyz * 2.0 - 1.0;
	vec3 nz = texture(n_tex, p.xy * 2.0 + 0.71).xyz * 2.0 - 1.0;
	vec3 bump = vec3(0.0, nx.y, nx.x) * w.x + vec3(ny.x, 0.0, ny.y) * w.y + vec3(nz.x, nz.y, 0.0) * w.z;

	vec3 c = mix(dark, base, smoothstep(0.05, 0.75, m.r * 0.65 + md.g * 0.35));
	c = mix(c, vein, m.b * vein_amt);
	c *= 0.86 + 0.28 * md.r;
	float wear = max(m.a, md.a * 0.5) * wear_amt;
	c = mix(c, dark * 0.45, wear);
	float r = mix(rough_lo, rough_hi, clamp(md.g * 0.6 + m.r * 0.4 + wear, 0.0, 1.0));

	if (joint.x > 0.0 && w.y < 0.5) {
		float u = w.x > w.z ? wp.z : wp.x;
		float row = floor(wp.y / joint.y);
		vec2 q = vec2(u / joint.x + 0.5 * mod(row, 2.0), wp.y / joint.y);
		vec2 e = (0.5 - abs(fract(q) - 0.5)) * joint;
		float d = min(e.x, e.y) + (md.g - 0.5) * 0.012;
		float j = 1.0 - smoothstep(0.004, 0.022, d);
		float id = fract(sin(dot(floor(q), vec2(127.1, 311.7))) * 43758.5);
		c *= mix(1.0, 0.88 + 0.24 * id, 0.7);
		c = mix(c, dark * 0.35, j * joint_amt);
		r = mix(r, 0.95, j);
	}
	float g = grime * (1.0 - smoothstep(0.0, 1.5, wp.y + (m.r - 0.5) * 1.6)) * (1.0 - w.y);
	c = mix(c, dark * 0.55, g);
	float ms = moss_amt * smoothstep(0.45, 0.75, m.r * 0.6 + md.r * 0.5) * mix(1.0 - smoothstep(0.2, 2.6, wp.y), 1.0, w.y * 0.6);
	c = mix(c, moss * (0.6 + 0.8 * md.g), ms);
	r = mix(r, 0.95, ms);
	ALBEDO = c * tint;
	ROUGHNESS = r;
	METALLIC = metal * (1.0 - ms) * (1.0 - wear * 0.5);
	SPECULAR = 0.45;
	vec3 n = normalize(wn + bump * normal_amt);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
	AO = 1.0 - 0.6 * wear;
	if (glow_line > 0.0 && w.y < 0.5) {
		float l = 1.0 - smoothstep(0.012, 0.022, abs(wp.y - glow_line));
		EMISSION = glow_col * l * 3.0;
	}
}
