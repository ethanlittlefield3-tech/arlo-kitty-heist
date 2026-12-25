shader_type spatial;
// The city beyond the field: plain blocks with everything drawn on them. Windows sit back in the
// wall (their edges carry the shadow), some houses have ribs, some have bands, all have shops below.
render_mode diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform sampler2D t_grime : filter_linear_mipmap, repeat_enable;
varying vec3 local;
varying vec3 face;
varying flat vec4 look;     // a random number, width of a window bay, height of a floor, how much is glass
varying flat vec3 size;

void vertex() {
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	local = VERTEX * size;
	face = NORMAL;
	look = INSTANCE_CUSTOM;
}

float rnd(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float band(float x, float a, float b, float w) { return smoothstep(a - w, a + w, x) * (1.0 - smoothstep(b - w, b + w, x)); }

void fragment() {
	vec3 a = abs(face);
	vec3 wall = COLOR.rgb;
	float rough = 0.88;
	vec3 glow = vec3(0.0);
	if (a.y < 0.5) {
		bool east = a.x > 0.5;
		float wide = east ? size.z : size.x;
		float bays = max(1.0, floor(wide / look.y));
		vec2 p = vec2((east ? local.z : local.x) + wide * 0.5, local.y);
		vec2 bay = vec2(wide / bays, look.z);
		float grime = texture(t_grime, vec2(p.x * 0.013 + look.x, p.y * 0.004)).r;
		float base = step(p.y, 5.0) * step(look.z, 30.0);
		vec2 c = p / bay;
		if (base > 0.5) { c = vec2(p.x / (bay.x * 2.0), p.y / 5.0); bay = vec2(bay.x * 2.0, 5.0); }
		vec2 id = floor(c);
		vec2 f = fract(c);
		vec2 w = fwidth(p / bay) * 0.75 + 0.004;
		float kind = floor(look.x * 3.999);                         // 0 holes, 1 ribs, 2 bands, 3 holes in pairs
		float g = base > 0.5 ? 0.86 : look.w;
		float sill = base > 0.5 ? 0.12 : (kind == 1.0 ? 0.13 : 0.30);
		float head = base > 0.5 ? 0.74 : 0.86;
		if (kind == 2.0 && base < 0.5) g = 0.97;
		float x0 = 0.5 - g * 0.5; float x1 = 0.5 + g * 0.5;
		float gx = band(f.x, x0, x1, w.x);
		float gy = band(f.y, sill, head, w.y);
		float glass = gx * gy;
		float far = smoothstep(0.30, 0.9, max(w.x, w.y));
		// the glass lies back: its upper edge and the side towards the sun are in the shadow of the wall
		float deep = 0.32 / bay.y;
		float shade = 1.0 - band(f.y, head - deep, head + 0.01, w.y) * 0.75;
		shade *= 1.0 - band(f.x, x0 - 0.01, x0 + 0.22 / bay.x, w.x) * 0.45;
		float bars = band(fract((f.x - x0) / g * (kind == 2.0 ? 3.0 : 2.0) + 0.5), 0.5 - 0.045, 0.5 + 0.045, w.x * 2.5);
		float r = rnd(id + floor(look.x * 91.0) + (east ? 7.0 : 0.0));
		float blind = step(r, 0.34) * step(1.0 - (0.2 + r), (f.y - sill) / (head - sill));
		vec3 pane = mix(vec3(0.030, 0.040, 0.055), vec3(0.075, 0.080, 0.090), r);
		pane = mix(pane, vec3(0.30, 0.28, 0.25), blind * 0.8);
		pane = mix(pane, wall * 0.35, bars * (1.0 - far));
		// the wall: floors a little apart, ribs, a pale ledge under each window, a cornice, dirt running down
		wall *= 0.92 + 0.10 * rnd(vec2(id.y, look.x * 17.0));
		wall *= mix(0.72, 1.06, grime);
		if (kind == 1.0) wall *= mix(1.0, 1.10, 1.0 - gx);
		wall *= 1.0 + 0.16 * band(f.y, sill - 0.05, sill, w.y) * gx * (1.0 - far);
		wall *= 1.0 - 0.30 * band(f.y, sill - 0.11, sill - 0.05, w.y) * gx * (1.0 - far);
		float up = size.y - p.y;
		wall *= 1.0 + 0.14 * step(up, 1.3) - 0.30 * band(up, 1.3, 1.9, fwidth(p.y));
		wall *= mix(1.0, 0.78, base) * mix(0.80, 1.0, smoothstep(0.0, 9.0, p.y));
		pane *= shade;
		glass = mix(glass, g * (head - sill), far);
		wall = mix(wall, pane, glass);
		rough = mix(rough, 0.14, glass * (1.0 - blind));
		float lit = base > 0.5 ? step(0.35, r) * 0.6 : step(0.93, r);
		glow = vec3(1.0, 0.60, 0.28) * glass * lit * shade * (1.0 - bars) * mix(0.55, 0.05, far);
	} else {
		wall *= 0.55 * mix(0.7, 1.1, texture(t_grime, local.xz * 0.03).r);
	}
	ALBEDO = wall;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	EMISSION = glow;
}
