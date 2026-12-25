shader_type spatial;
// The force field: hexagons you only see when you come near, touch it, or look along it.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, world_vertex_coords;

uniform vec3 color : source_color = vec3(0.36, 0.42, 1.0);
uniform vec3 player = vec3(0.0, -999.0, 0.0);
uniform vec4 touches[8];          // where; w = when, in the field's own seconds
uniform float powers[8];
uniform float now = 0.0;
uniform float open = 0.0;         // 0 whole, 1 gone; it goes from the top down
uniform float top = 96.0;

varying vec3 at;

void vertex() { at = VERTEX; }

// distance to the edge of the hexagon (0 on the edge, 0.5 in the middle), and which one it is
vec3 hex(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 c = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - c.xy * s, p - (c.zw + 0.5) * s);
	bool first = dot(h.xy, h.xy) < dot(h.zw, h.zw);
	vec2 q = first ? h.xy : h.zw;
	vec2 id = first ? c.xy : c.zw + 0.5;
	vec2 a = abs(q);
	return vec3(0.5 - max(dot(a, s * 0.5), a.x), id);
}

float rnd(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	float cut = mix(top + 6.0, -6.0, open);
	float ragged = cut + 2.5 * sin(at.x * 0.31 + at.z * 0.27 + now * 3.0) + 1.5 * sin(at.x * 1.1 - at.z * 0.9);
	if (open > 0.0 && at.y > ragged) discard;

	float d = distance(at, player);
	float near = smoothstep(30.0, 3.0, d);
	float glow = 0.0;
	float wave = 0.0;
	for (int i = 0; i < 8; i++) {
		float t = now - touches[i].w;
		if (powers[i] <= 0.0 || t > 2.6) continue;
		float r = distance(at, touches[i].xyz);
		float w = 1.0 + 0.8 * powers[i];
		float front = t * 26.0;
		float off = (r - front) / (1.2 * w);                   // squared by hand: pow() of a negative number is undefined
		wave += powers[i] * exp(-off * off) * exp(-t * 1.7);
		glow += powers[i] * exp(-r / (2.2 * w)) * exp(-t * 2.4);
	}
	float foot = exp(-at.y / 1.4) * 0.55 + exp(-at.y / 7.0) * 0.10;
	float edge = max(1.0 - abs(dot(normalize(VIEW), normalize(NORMAL))), 0.0);
	float along = pow(edge, 5.0);
	float band = (fract(at.y / 60.0 - now * 0.045) - 0.5) * 34.0;
	float sweep = exp(-band * band) * 0.05;
	float rim = open > 0.0 ? exp(-(ragged - at.y) / 1.6) * 1.8 : 0.0;
	float want = near * 0.55 + wave + glow + foot + along * 0.14 + sweep + rim + 0.006;

	vec2 uv = UV / 1.9;
	vec3 h = hex(uv);
	float fw = max(fwidth(uv.x), fwidth(uv.y));
	float lines = 1.0 - smoothstep(0.015, 0.045 + fw * 1.2, h.x);
	lines = mix(lines, 0.12, smoothstep(0.18, 0.55, fw));
	float cell = rnd(h.yz);
	float flick = 0.5 + 0.5 * sin(now * (0.7 + cell * 2.3) + cell * 40.0);
	float fill = 0.10 + 0.30 * flick * smoothstep(0.62, 1.0, cell);
	float inner = smoothstep(0.30, 0.0, h.x) * 0.18;
	float light = want * (lines * 1.0 + fill + inner) + wave * 0.25 + glow * 0.35;

	ALBEDO = mix(color, vec3(0.85, 0.88, 1.0), clamp(wave + glow * 0.8 + rim * 0.5, 0.0, 0.8)) * light * 1.7;
	ALPHA = 1.0;
}
