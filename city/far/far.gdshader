shader_type spatial;
// The city beyond the field: plain boxes with the whole front drawn on them. Ten kinds of house, and
// no two alike: how wide a bay is, how high a floor, how much of it is glass, which rooms are lit.
// Glass towers show the sky, every pane a little crooked. Nothing here throws or takes real shadows:
// the shadow of the houses in front lies on the lower floors as steps, as high as COLOR.a says.
render_mode diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform sampler2D t_grime : filter_linear_mipmap, repeat_enable;
uniform vec3 sun = vec3(-0.80, 0.37, 0.47);
varying vec3 local;
varying vec3 face;
varying flat vec4 look;     // kind (CitySkyline) + a random number, width of a window bay, height of a floor, how much is glass
varying flat vec3 size;
varying flat float foot;    // where this box begins above the street

void vertex() {
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	local = VERTEX * size;
	face = NORMAL;
	look = INSTANCE_CUSTOM;
	foot = MODEL_MATRIX[3].y;
}

float rnd(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float band(float x, float a, float b, float w) { return smoothstep(a - w, a + w, x) * (1.0 - smoothstep(b - w, b + w, x)); }

void fragment() {
	vec3 wall = COLOR.rgb;
	float kind = floor(look.x + 0.001); float own = fract(look.x);
	float rough = 0.88; float metal = 0.0; vec3 glow = vec3(0.0);
	if (abs(face.y) < 0.5) {
		bool east = abs(face.x) > 0.5;
		float wide = east ? size.z : size.x;
		vec2 p = vec2((east ? local.z : local.x) + wide * 0.5, local.y);
		float grime = texture(t_grime, vec2(p.x * 0.013 + own, (p.y + foot) * 0.004 + own * 3.0)).r;
		float up = size.y - p.y;
		float away = fwidth(p.y);
		if (kind > 7.5) {                                               // things on roofs, ledges, masts
			wall *= mix(0.65, 1.05, grime) * (1.0 - 0.25 * step(0.92, fract(p.x / 2.4)) * (1.0 - smoothstep(0.05, 0.3, away)));
			if (kind > 8.5) glow = vec3(1.0, 0.03, 0.01) * 9.0 * step(up, max(size.y * 0.05, 0.6)) * step(0.55, fract(TIME * 0.45 + own));
		} else {
			bool shop = foot < 0.5 && p.y < 5.0;
			float bays = max(1.0, floor(wide / look.y + 0.5));
			vec2 bay = vec2(wide / bays, look.z);
			vec2 c = vec2(p.x / bay.x, (p.y - (foot < 0.5 ? 5.0 : 0.0)) / bay.y);
			float g = look.w; float sill = 0.30; float head = 0.86; float bars = 2.0; float deep = 0.32; bool sky = false;
			if (shop) {
				float n = max(1.0, floor(wide / 5.2 + 0.5)); bay = vec2(wide / n, 5.0); c = p / bay; g = 0.86; sill = 0.10; head = 0.70; deep = 0.5; bars = 3.0;
			} else if (kind < 0.5) {
			} else if (kind < 1.5) { sill = 0.0; head = 1.0; deep = 0.0; g = 0.60; bars = 2.0;          // piers from the street to the roof
			} else if (kind < 2.5) { g = 0.985; sill = 0.36; head = 0.92; bars = 3.0;                   // bands
			} else if (kind < 3.5) { c.x *= 2.0; bay.x *= 0.5; g = 0.56; head = 0.84; bars = 1.0;         // pairs
			} else if (kind < 4.5) { g = 0.97; sill = 0.02; head = 0.985; bars = 2.0; deep = 0.0; sky = true;   // glass
			} else if (kind < 5.5) { g = 0.94; sill = 0.30; head = 0.90; deep = 1.5; bars = 2.0;          // balconies
			} else if (kind < 6.5) { c.y *= 0.5; bay.y *= 2.0; g = 0.80; sill = 0.08; head = 0.92; deep = 0.9; bars = 2.0;   // a big grid, two floors to a hole
			} else { g = 0.95; sill = 0.20; head = 0.97; deep = 0.0; bars = 3.0; sky = true; }            // glass with crosses of steel
			vec2 id = floor(c); vec2 f = fract(c);
			vec2 w = vec2(fwidth(p.x) / bay.x, away / bay.y) * 0.75 + 0.004;
			float x0 = 0.5 - g * 0.5; float x1 = 0.5 + g * 0.5;
			float gx = band(f.x, x0, x1, w.x); float gy = band(f.y, sill, head, w.y);
			float glass = gx * gy;
			float far = smoothstep(0.30, 0.9, max(w.x, w.y));
			float r = rnd(id + floor(own * 91.0) + (east ? 7.0 : 0.0));
			float floor_ = rnd(vec2(id.y, floor(own * 57.0)));
			// the glass lies back: its upper edge and the side towards the sun are in the shadow of the wall
			float shade = 1.0 - band(f.y, head - deep / bay.y, head + 0.01, w.y) * 0.72 * step(0.01, deep);
			shade *= 1.0 - band(f.x, x0 - 0.01, x0 + deep * 0.7 / bay.x, w.x) * 0.5 * step(0.01, deep);
			float bar = band(fract((f.x - x0) / g * bars + 0.5), 0.5 - 0.04, 0.5 + 0.04, w.x * bars) * step(0.02, f.x - x0) * step(0.02, x1 - f.x);
			float blind = step(r, 0.30) * step(1.0 - (0.2 + r * 1.6), (f.y - sill) / (head - sill)) * (sky || shop ? 0.0 : 1.0);
			vec3 pane = mix(vec3(0.022, 0.030, 0.042), vec3(0.060, 0.066, 0.076), r);
			pane = mix(pane, vec3(0.26, 0.24, 0.21), blind * 0.8);
			// the wall: floors a little apart, dirt running down, a ledge under every window
			wall *= 0.92 + 0.10 * floor_; wall *= mix(0.66, 1.06, grime);
			if (kind < 0.5 || (kind > 2.5 && kind < 3.5)) {
				wall *= 1.0 + 0.30 * band(f.y, sill - 0.055, sill, w.y) * gx * (1.0 - far);
				wall *= 1.0 - 0.34 * band(f.y, sill - 0.12, sill - 0.055, w.y) * gx * (1.0 - far);
				wall *= 1.0 + 0.18 * band(f.y, 0.965, 1.0, w.y) * step(own, 0.5);
			} else if (kind < 1.5 && !shop) {                               // dark sheets between the floors, piers with a bright and a dark side
				float sheet = 1.0 - band(f.y, 0.30, 1.01, w.y); pane = mix(pane, COLOR.rgb * 0.42, sheet); r = mix(r, 0.0, sheet); blind = max(blind, sheet);
				wall *= 1.0 + 0.16 * band(f.x, x1, x1 + (1.0 - g) * 0.2, w.x) - 0.30 * band(f.x, x0 - (1.0 - g) * 0.16, x0, w.x);
				shade *= 1.0 - 0.45 * band(f.x, x0, x0 + 0.13, w.x);
			} else if (kind < 2.5) {
				wall *= 1.0 - 0.22 * band(f.x, 0.985, 1.01, w.x) - 0.35 * band(f.y, 0.0, 0.035, w.y) * (1.0 - far);
			} else if (kind > 4.5 && kind < 5.5 && !shop) {                 // the parapet of a balcony, the floor over it, the wall between two flats
				float rail = band(f.y, 0.02, 0.29, w.y) * gx; wall = mix(wall, own > 0.5 ? COLOR.rgb * 1.25 : mix(COLOR.rgb, vec3(0.10, 0.12, 0.13), 0.75), rail);
				pane = mix(pane, COLOR.rgb * 0.30, step(0.52, f.x) * 0.9); r = mix(r, 0.2, step(0.52, f.x));
			} else if (kind > 5.5 && kind < 6.5) {
				pane = mix(pane, COLOR.rgb * 0.30, band(f.y, 0.46, 0.54, w.y));
			}
			pane = mix(pane, COLOR.rgb * 0.30, bar * (1.0 - far) * (sky ? 0.0 : 1.0));
			if (shop) {                                                     // awnings and signs over the shops
				vec3 paint = 0.10 + 0.45 * vec3(rnd(id + 3.1 + own), rnd(id + 5.7 + own), rnd(id + 9.2 + own)); paint = mix(paint, COLOR.rgb, 0.35);
				wall = mix(wall * 0.8, paint, band(f.y, 0.72, 0.86, w.y) * gx * step(0.25, r));
				wall *= 1.0 - 0.45 * band(f.y, 0.69, 0.725, w.y);
			}
			float lit = shop ? step(0.30, r) * 0.55 : max(step(0.915, r), step(0.90, floor_) * 0.45 * step(0.12, r));
			if (kind > 0.5 && kind < 1.5 && !shop) lit *= step(0.30, f.y);
			glow = mix(vec3(1.0, 0.58, 0.26), vec3(1.0, 0.82, 0.62), step(0.6, fract(r * 13.0))) * glass * lit * shade * (1.0 - bar) * (1.0 - blind) * mix(0.62, 0.10, far);
			pane *= shade;
			float share = mix(glass, g * (head - sill), far);
			if (sky && !shop) {
				float line = max(1.0 - gy, 1.0 - gx); float mull = max(line, bar * 0.8); float back = 1.0 - band(f.y, 0.24, 1.01, w.y);   // the sheet in front of each floor
				vec3 tint = COLOR.rgb * mix(0.86, 1.08, r) * mix(1.0, 0.62, back);
				if (kind > 6.5) {                                             // crosses over eight floors, and the corners
					vec2 q = vec2(p.x / wide * max(1.0, floor(wide / (look.z * 8.0) + 0.5)), p.y / (look.z * 8.0)); q = fract(q);
					float thick = 0.028; float soft = max(fwidth(q.x) + fwidth(q.y), 0.004); float d = min(abs(q.x - q.y), abs(q.x + q.y - 1.0)); d = min(d, min(q.y, 1.0 - q.y));
					float cross_ = 1.0 - smoothstep(thick, thick + soft, d); cross_ = max(cross_, step(min(p.x, wide - p.x), 0.9)); mull = max(mull, cross_); tint = mix(tint, vec3(0.055), cross_);
				}
				metal = mix(0.86 * (1.0 - mull * 0.9), 0.75, far); rough = mix(0.10, 0.22, far) + 0.35 * mull; wall = mix(tint, COLOR.rgb * 0.26, mull * (1.0 - far * 0.7));
				vec2 t = (vec2(rnd(id + 21.0), rnd(id + 43.0)) - 0.5) * vec2(0.030, 0.022) * (1.0 - far);
				vec3 side = (VIEW_MATRIX * vec4(east ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0), 0.0)).xyz; vec3 high = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
				NORMAL = normalize(NORMAL + side * t.x + high * t.y);
				glow *= 0.7;
			} else {
				wall = mix(wall, pane, share); rough = mix(rough, 0.14, share * (1.0 - blind));
			}
			// a ledge along the roof, and its shadow
			wall *= 1.0 + 0.20 * step(up, 1.1) - 0.42 * band(up, 1.1, 1.9, away);
		}
		// what the houses in front leave of the sun, and the dusk down in the street
		if (dot(face, sun) > 0.0) {
			float at = p.x / 17.0 + own * 9.0; float high = COLOR.a * 100.0 * (0.35 + 0.65 * rnd(vec2(floor(at), 3.0 + own)));
			float dark = 1.0 - smoothstep(high - away - 0.05, high + away + 0.05, p.y + foot);
			wall *= mix(vec3(1.0), vec3(0.34, 0.40, 0.52), dark * step(0.005, COLOR.a));
		}
		wall *= mix(0.72, 1.0, smoothstep(0.0, 11.0, p.y + foot));
	} else {                                                          // a roof: its edge, the shadow of the edge, dirt
		vec2 e = size.xz * 0.5 - abs(local.xz); float lip = step(min(e.x, e.y), 0.4) * step(3.0, min(size.x, size.z)) * (kind < 7.5 ? 1.0 : 0.0);
		float grime = texture(t_grime, local.xz * 0.03 + own).r;
		wall = mix(mix(vec3(0.085, 0.085, 0.09), wall, 0.18) * mix(0.6, 1.5, grime), COLOR.rgb * 0.95, max(lip, kind < 7.5 ? 0.0 : 0.6));
		if (kind < 7.5 && lip < 0.5) wall *= 1.0 - 0.6 * max(step(local.x + size.x * 0.5, 2.3), step(size.z * 0.5 - local.z, 1.5));
	}
	ALBEDO = wall;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	EMISSION = glow;
}
