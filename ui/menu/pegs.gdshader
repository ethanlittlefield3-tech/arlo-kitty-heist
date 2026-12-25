shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
// A seam of holes drilled into the title's wall, two rows, and the heads of the rail spikes that were driven in.
// Units are those of the wall. The light is the wall's: a soft sky from above, for the sun is behind it.

const int MOST = 48;
const float SWING = 0.07;

uniform sampler2D concrete : filter_linear_mipmap, repeat_enable;
uniform int holes = 35;
uniform float pace = 47.0;                                 // from one hole of a row to the next
uniform float age[48];                                     // seconds since a spike began to fall, below 0: empty
uniform float fresh[48];                                   // 1: painted, 0: bare steel
uniform vec4 hot : source_color = vec4(1.0, 0.478, 0.141, 1.0);
uniform float fine = 1.0;                                  // real pixels in a unit
uniform float flashes = 1.0;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

float hash(float n) {
	return fract(sin(n * 12.9898 + 4.137) * 43758.5453);
}

vec2 middle(int n) {
	bool low = n % 2 == 1;
	return vec2(30.0 + (float(n / 2) + (low ? 0.5 : 0.0)) * pace, low ? 81.0 : 33.0);
}

float box(vec2 p, vec2 half_, float r) {
	vec2 q = abs(p) - half_ + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

vec2 turned(vec2 p, float a) {
	return vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a));
}

// A spike's head: wider at the top, where it holds the rail.
float shape(vec2 p) {
	p.x /= 1.0 - 0.012 * p.y;
	return box(p, vec2(15.0, 12.5), 5.0);
}

void over(inout vec4 under, vec3 col, float a) {
	under = vec4(mix(under.rgb, col, a), under.a + a * (1.0 - under.a));
}

void fragment() {
	vec4 c = vec4(0.0);
	vec3 grit = textureLod(concrete, at / 260.0 + 0.23, 0.0).rgb;
	vec3 fleck = textureLod(concrete, at / 96.0 + 0.61, 0.0).rgb;
	float soft = 0.75 / fine;
	for (int k = 0; k < 8; k++) {                          // the four nearest of each row: a shadow falls wide
		int row = k / 4;
		float along = (at.x - 30.0) / pace - (row == 1 ? 0.5 : 0.0);
		int n = (int(floor(along)) + k % 4 - 1) * 2 + row;
		if (n < 0 || n >= holes || n >= MOST) {
			continue;
		}
		vec2 p = at - middle(n);
		float r = length(p);
		// ---- the hole, with the face of the concrete crumbled off round it
		float crumb = r - 10.5 - 7.0 * (grit.b - 0.45) - 5.0 * (fleck.b - 0.45);
		over(c, vec3(0.235, 0.225, 0.215) * (0.45 + 1.1 * fleck.b), smoothstep(1.2, -1.2, crumb) * 0.85);
		over(c, vec3(0.020, 0.021, 0.026), smoothstep(soft, -soft, r - 7.6));
		over(c, vec3(0.30, 0.31, 0.34) * (0.5 + fleck.b), smoothstep(soft, -soft, r - 7.6) * smoothstep(1.4, 5.6, r) * smoothstep(0.25, 0.95, p.y / max(r, 0.01)) * 0.75);
		float a = age[n];
		if (a < 0.0) {
			continue;
		}
		// ---- what it throws up as it goes in
		float t = a - SWING;
		if (t > 0.0 && t < 0.5) {
			float far = 14.0 + 26.0 * (1.0 - exp(-t * 11.0));
			float ragged = r + 26.0 * (grit.b - 0.5) + 9.0 * (fleck.b - 0.5);
			float puff = smoothstep(far, far * 0.35, ragged) * (1.0 - t / 0.5) * (1.0 - t / 0.5) * smoothstep(0.25, 0.60, fleck.b);
			over(c, vec3(0.55, 0.51, 0.46), puff * 0.8);
		}
		// ---- the head: it comes from above, and sits a little crooked, as they do
		float down = clamp(a / SWING, 0.0, 1.0);
		float big = mix(1.9, 1.0, down * down);
		float lift = 1.0 - down * down;
		float lean = (hash(float(n)) - 0.5) * 0.42;
		vec2 q = turned(p - vec2(hash(float(n) + 9.0) - 0.5, hash(float(n) + 21.0) - 0.5) * 2.4 - vec2(6.0, -34.0) * lift, lean) / big;
		vec2 shade = turned(p - vec2(-1.0, 6.5) - vec2(-14.0, 26.0) * lift, lean) / big;
		over(c, vec3(0.012, 0.012, 0.016), smoothstep(4.5 + 14.0 * lift, -4.5, shape(shade)) * mix(0.35, 0.80, down));
		float d = shape(q);
		float body = smoothstep(soft, -soft, d) * smoothstep(0.0, 0.35, down);
		if (body > 0.0) {
			vec2 out_ = normalize(vec2(shape(q + vec2(0.7, 0.0)) - shape(q - vec2(0.7, 0.0)), shape(q + vec2(0.0, 0.7)) - shape(q - vec2(0.0, 0.7))) + 0.0001);
			float bevel = smoothstep(-5.5, -0.5, d);
			vec2 dent = (fleck.rg - 0.5) * 0.55 + (grit.rg - 0.5) * 0.5;
			vec2 way = turned(out_ * bevel * 0.95 + q * vec2(0.012, 0.018), -lean) + dent;
			float sky = 0.60 - 0.80 * way.y;                          // more light on what leans up
			float shine = pow(max(0.0, 1.0 - length(way - vec2(0.18, -0.42)) * 1.5), 3.0);
			vec3 steel = vec3(0.62, 0.61, 0.59) * (0.70 + 0.55 * fleck.b);
			vec3 paint = hot.rgb * (0.86 + 0.25 * grit.b);
			float worn = smoothstep(0.46, 0.60, fleck.b * 0.65 + grit.b * 0.35 + 0.22 * bevel);  // the hammer took the paint off its edges
			vec3 base = mix(steel, mix(paint, steel * 1.1, worn * 0.7), fresh[n]);
			vec3 col = base * clamp(sky, 0.12, 1.5) + vec3(0.9, 0.93, 1.0) * shine * 0.55;
			col *= 0.55 + 0.45 * smoothstep(0.2, -2.2, d);
			col += vec3(1.0, 0.75, 0.45) * exp(-max(t, 0.0) * 13.0) * step(0.0, t) * 0.8 * flashes;
			over(c, col, body);
		}
	}
	COLOR = vec4(c.rgb * c.a, c.a);
}
