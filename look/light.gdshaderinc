// Light from the light volume (look/light_volume.gd), for any material that stands in the block:
//
//   #include "res://look/light.gdshaderinc"
//   void fragment() { ...; LOOK_LIGHT; }        // as the last line, once NORMAL and ROUGHNESS are set
//                          LOOK_LIGHT_N(n)      // when NORMAL was bent by hand: n = the plain one
//                          LOOK_MIRROR_N(n)     // for glass and still water: the sky is mirrored only where
//                                               // nothing stands in the way of it
//
// It takes the place of Godot's flat light on what the sun does not reach, and dims the sky's
// reflection where no sky can be seen. A few looks into one 3D texture. Where the volume ends, on the
// lowest quality, or before the light has been worked out, Godot's own light comes back by itself.
//
// Smoke, dust and other things with no surface: `vec3 look_air(vec3 p)` is the light at a place in the
// world, sun and all: multiply their color by it (unshaded).

global uniform sampler3D light_box : filter_linear, repeat_disable;
global uniform float light_on;

const vec3 LIGHT_CELLS = vec3(240.0, 80.0, 240.0);
const vec3 LIGHT_CORNER = vec3(-120.0, 0.0, -120.0);

// at: metres from the volume's corner. face: +x -x +y -y +z -z, 6 = (sky seen, sun seen, worked out).
// Where a wall runs through a cell all of it is 0, so dividing by a leaves the wall's far side out.
vec4 light_face(vec3 at, float face) {
	return textureLod(light_box, vec3(at.xy / LIGHT_CELLS.xy, (clamp(at.z, 0.5, LIGHT_CELLS.z - 0.5) + face * LIGHT_CELLS.z) / (LIGHT_CELLS.z * 7.0)), 0.0);
}

// The light a surface that looks along n gets there. Deep inside a wall nothing is known: dim.
vec3 light_from(vec3 at, vec3 n) {
	vec3 q = n * n;
	vec4 x = light_face(at, n.x > 0.0 ? 0.0 : 1.0), y = light_face(at, n.y > 0.0 ? 2.0 : 3.0), z = light_face(at, n.z > 0.0 ? 4.0 : 5.0);
	float k = 11.0 / max(x.a, 0.02);
	vec3 light = exp2(x.rgb * k - 8.5) * q.x + exp2(y.rgb * k - 8.5) * q.y + exp2(z.rgb * k - 8.5) * q.z;
	return mix(vec3(0.05), light, smoothstep(0.02, 0.12, x.a));
}

// 1 inside the volume, 0 outside, with a soft edge of three metres.
float light_here(vec3 at) {
	vec2 side = abs(at.xz - LIGHT_CELLS.xz * 0.5) - LIGHT_CELLS.xz * 0.5;
	return light_on * clamp(-max(max(side.x, side.y), at.y - LIGHT_CELLS.y) / 3.0, 0.0, 1.0);
}

// Where to ask for the light of a surface at p: a little off it, and towards the eye. What the eye
// sees has no wall between, so that way never leads into the room next door. Under a ceiling and over
// a floor the cells are wall: then from the middle of the room, and in a corner from further on.
void light_place(vec3 p, vec3 flat_n, vec3 eye, float off, out vec3 at, out vec4 air) {
	at = p - LIGHT_CORNER + flat_n * 0.6 - eye * min(0.7, off * 0.6);
	air = light_face(at, 6.0);
	if (air.a < 0.6) {
		float up = light_face(at + vec3(0.0, 0.8, 0.0), 6.0).a, down = light_face(at - vec3(0.0, 0.8, 0.0), 6.0).a;
		at.y += 0.85 * smoothstep(0.6, 0.35, air.a) * clamp((up - down) * 1.5 - sign(eye.y) * 0.6, -1.0, 1.0);
		air = light_face(at, 6.0);
		if (air.a < 0.35) {
			at += (flat_n * 0.3 - eye * min(1.8, off * 0.5)) * smoothstep(0.35, 0.12, air.a);
			air = light_face(at, 6.0);
		}
	}
}

// p, n, flat_n in the world. irr: what to write to IRRADIANCE, rad: to RADIANCE.
void look_light(vec3 p, vec3 n, vec3 flat_n, vec3 eye, float off, float rough, out vec4 irr, out vec4 rad) {
	irr = vec4(0.0);
	rad = vec4(0.0);
	float here = light_here(p - LIGHT_CORNER);
	if (here <= 0.0) return;
	vec3 at;
	vec4 air;
	light_place(p, flat_n, eye, off, at, air);
	irr = vec4(light_from(at, n), here);
	// what a surface mirrors: the sky only as far as some of it can be seen from here
	vec3 r = reflect(eye, n);
	float sky_seen = clamp(air.r / max(air.a, 0.02) * 2.2, 0.0, 1.0);
	rad = vec4(light_from(at + r * 1.2, normalize(mix(r, n, rough * 0.5))), (1.0 - sky_seen) * here);
}

// How far the sky stands open along r from `at`: 1 = nothing in the way. A mirror shows the sky only
// there; elsewhere it shows (softly) the house across the street. Six looks: for glass and water.
float light_open(vec3 at, vec3 r) {
	float open = r.y < -0.02 ? 0.0 : 1.0;
	float t = 2.5;
	for (int i = 0; i < 6 && open > 0.0; i++) {
		vec3 q = at + r * t;
		vec2 side = abs(q.xz - LIGHT_CELLS.xz * 0.5) - LIGHT_CELLS.xz * 0.5;
		if (max(max(side.x, side.y), q.y - LIGHT_CELLS.y) > 0.0) break;
		vec4 air = light_face(q, 6.0);
		open = min(open, smoothstep(0.03, 0.20, air.r) * smoothstep(0.35, 0.75, air.a));
		t *= 1.95;
	}
	return open;
}

// As look_light, for a clear mirror.
void look_mirror(vec3 p, vec3 n, vec3 flat_n, vec3 eye, float off, out vec4 irr, out vec4 rad) {
	irr = vec4(0.0);
	rad = vec4(0.0);
	float here = light_here(p - LIGHT_CORNER);
	if (here <= 0.0) return;
	vec3 at;
	vec4 air;
	light_place(p, flat_n, eye, off, at, air);
	irr = vec4(light_from(at, n), here);
	vec3 r = reflect(eye, n);
	rad = vec4(light_from(at + r * 1.5, r), (1.0 - light_open(at, r)) * here);
}

// The light in the air at p (world), from all sides, the sun's own with it.
global uniform vec4 light_sun;
vec3 look_air(vec3 p) {
	vec3 at = p - LIGHT_CORNER;
	float here = light_here(at);
	vec4 air = light_face(at, 6.0);
	vec3 all = (light_from(at, vec3(0.0, 1.0, 0.0)) + light_from(at, vec3(0.7071, 0.0, 0.7071)) + light_from(at, vec3(-0.7071, 0.0, -0.7071))) / 3.0;
	all += light_sun.rgb * 0.28 * clamp(air.g / max(air.a, 0.05), 0.0, 1.0);
	return mix(vec3(0.42, 0.44, 0.50) + light_sun.rgb * 0.16, all, here * step(0.05, air.a));
}

#define LOOK_LIGHT_N(FLAT) { \
	mat3 light_view = mat3(INV_VIEW_MATRIX); \
	look_light((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, light_view * NORMAL, light_view * (FLAT), light_view * normalize(VERTEX), length(VERTEX), ROUGHNESS, IRRADIANCE, RADIANCE); }
#define LOOK_LIGHT LOOK_LIGHT_N(NORMAL)
#define LOOK_MIRROR_N(FLAT) { \
	mat3 light_view = mat3(INV_VIEW_MATRIX); \
	look_mirror((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, light_view * NORMAL, light_view * (FLAT), light_view * normalize(VERTEX), length(VERTEX), IRRADIANCE, RADIANCE); }
