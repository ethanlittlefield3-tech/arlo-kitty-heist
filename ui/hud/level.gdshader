shader_type spatial;
render_mode cull_back, depth_draw_opaque, shadows_disabled, ambient_light_disabled, fog_disabled;
// A spirit level: the bubble runs to the high side, and away from where you are being pushed.

uniform float view = 1.7320508;
uniform float bubble = 0.0;       // -1 left end, 1 right end
uniform float sun_seen = 1.0;
uniform float alarm = 0.0;
uniform vec3 sky_side : source_color = vec3(0.86, 0.66, 0.48);

void vertex() {
	mat4 p = PROJECTION_MATRIX;
	float aspect = abs(p[1][1] / p[0][0]);
	p[0][0] = sign(p[0][0]) * view / aspect;
	p[1][1] = sign(p[1][1]) * view;
	POSITION = p * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	POSITION.z = mix(POSITION.w, POSITION.z, 0.05);
}

void fragment() {
	// UV.x along the tube 0..1, UV.y across it 0..1
	vec2 p = vec2((UV.x - 0.5) * 11.0, UV.y * 2.0 - 1.0);
	vec3 oil = vec3(0.40, 0.52, 0.04);
	float shade = 1.0 - 0.62 * p.y * p.y;
	vec2 q = (p - vec2(bubble * 3.6, -0.12)) / vec2(1.35, 0.62);
	float r = length(q);
	float w = fwidth(r);
	float inside = 1.0 - smoothstep(1.0 - w, 1.0, r);
	float edge = smoothstep(0.66, 0.96, r) * inside;
	// air: pale, a dark rim where it bends the light, brightest low in it
	vec3 air = vec3(0.86, 0.90, 0.56) * (0.86 + 0.30 * q.y);
	vec3 c = mix(oil * shade, air, inside);
	c = mix(c, oil * 0.42, edge * 0.85);
	float line = min(abs(abs(p.x) - 1.75), 1.0);
	c = mix(c, vec3(0.03), 1.0 - smoothstep(0.07, 0.07 + fwidth(p.x), line));
	ALBEDO = c;
	ROUGHNESS = 0.18;
	EMISSION = c * sky_side * 0.55;
	EMISSION += c * vec3(1.0, 0.05, 0.02) * alarm * 0.7;
	EMISSION += vec3(1.0, 0.95, 0.85) * smoothstep(0.16, 0.05, abs(p.y + 0.55)) * 0.22;
}

void light() {
	float free = LIGHT_IS_DIRECTIONAL ? sun_seen : 1.0;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * ATTENUATION * free * (0.25 + 0.75 * max(dot(NORMAL, LIGHT), 0.0)) * 0.8;
	vec3 h = normalize(VIEW + LIGHT);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * ATTENUATION * free * pow(max(dot(NORMAL, h), 0.0), 90.0) * 0.9;
}
