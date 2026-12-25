shader_type spatial;
// The bay in the west: small waves that carry the sun.
render_mode world_vertex_coords, diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform sampler2D t_grime : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 at;

void vertex() { at = VERTEX; NORMAL = vec3(0.0, 1.0, 0.0); }

vec2 slope(vec2 p) {
	const float e = 0.004;
	float h = texture(t_grime, p).r;
	return vec2(texture(t_grime, p + vec2(e, 0.0)).r - h, texture(t_grime, p + vec2(0.0, e)).r - h) / e;
}

void fragment() {
	vec2 p = at.xz;
	vec2 s = slope(p * 0.011 + TIME * vec2(0.0040, 0.0016)) * 0.030 + slope(p * 0.037 + TIME * vec2(-0.0050, 0.0090)) * 0.018 + slope(p * 0.13 + TIME * vec2(0.013, -0.011)) * 0.010;
	float far = smoothstep(60.0, 900.0, length(VERTEX));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-s.x, 1.0 + far * 1.2, -s.y)), 0.0)).xyz);
	ALBEDO = vec3(0.018, 0.040, 0.052);
	ROUGHNESS = mix(0.10, 0.24, far);
	SPECULAR = 0.65;
}
