shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;
// The water out of a broken hydrant: up through the middle in one white rope, over the top, and
// down around it in strings that break into drops.

uniform float high = 9.0;       // metres to the top
uniform float flow = 1.0;       // 1 full pressure, 0 dry

varying float along;            // 0 pipe, 1 top, 2 street
varying float around;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// The same all round: the seam does not show.
float ring(float a, float k, float y) {
	vec2 c = vec2(cos(a * 6.28318), sin(a * 6.28318)) * k;
	return noise(c + vec2(y, y * 0.7) + 40.0);
}

void vertex() {
	along = UV.y;
	around = UV.x;
	float fall = clamp(UV.y - 1.0, 0.0, 1.0);
	float shake = ring(UV.x, 1.1, UV.y * 3.0 - TIME * 3.0) - 0.5;
	vec2 d = normalize(VERTEX.xz + vec2(0.0001));
	VERTEX.xz *= mix(0.7, 1.0, flow) * (1.0 + shake * mix(0.3, 0.45, fall));
	// The top sways, and what falls from it sways a little later.
	vec2 sway = vec2(sin(TIME * 2.3 - fall * 1.5) + 0.5 * sin(TIME * 5.1 - fall * 3.0), cos(TIME * 1.9 - fall * 1.5));
	VERTEX.xz += sway * 0.14 * smoothstep(0.1, 1.0, UV.y);
	VERTEX.y = VERTEX.y * high * (1.0 + 0.05 * sin(TIME * 7.0) * (1.0 - fall)) + shake * 0.5 * smoothstep(0.8, 1.2, UV.y);
	NORMAL = normalize(vec3(d.x, 0.45, d.y));
}

void fragment() {
	float up = 1.0 - smoothstep(0.9, 1.1, along);
	float fall = clamp(along - 1.0, 0.0, 1.0);
	float y = fall * fall * high;                        // metres it has fallen
	float rise = along * high * 0.55;
	float rope = ring(around, 2.2, rise * 1.1 - TIME * 13.0) * 0.6 + ring(around, 5.0, rise * 2.6 - TIME * 19.0) * 0.4;
	// Sheets at the top, strings below, drops at the end.
	float speed = 3.0 + 9.0 * fall;
	float sheet = ring(around, 4.0, y * 0.45 - TIME * 3.0);
	float strings = ring(around, 11.0, y * 0.35 - TIME * speed * 0.35);
	float drops = ring(around, 26.0, y * 3.2 - TIME * speed * 1.4);
	float body = mix(sheet * 0.6 + strings * 0.4, strings * 0.45 + drops * 0.55, smoothstep(0.05, 0.6, fall));
	float edge = mix(0.34, 0.6, smoothstep(0.0, 0.9, fall));
	float a_up = mix(0.6, 0.97, smoothstep(0.25, 0.6, rope));
	float a_down = smoothstep(edge, edge + 0.22, body) * mix(0.75, 0.5, fall);
	float foam = mix(body, rope, up);
	ALBEDO = mix(vec3(0.50, 0.62, 0.65), vec3(0.90, 0.94, 0.95), smoothstep(0.3, 0.7, foam));
	ROUGHNESS = 0.35;
	SPECULAR = 0.4;
	BACKLIGHT = vec3(0.4, 0.42, 0.42);
	ALPHA = (a_up * up + a_down * (1.0 - up)) * smoothstep(0.0, 0.15, flow);
}
