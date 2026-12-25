// Light from the light volume (look/light_volume.gd), for any material that stands in the block:
//
//   #include "res://look/light.gdshaderinc"
//   void fragment() { ...; LOOK_LIGHT; }        // as the last line, once NORMAL and ROUGHNESS are set
//                          LOOK_LIGHT_N(n)      // when NORMAL was bent by hand: n = the plain one
//                          LOOK_MIRROR_N(n)     // for glass: it mirrors the houses across the street, and
//                                               // the sky only where nothing stands in the way of it
//                          LOOK_WATER_N(n)      // the same for still water on the ground
//
// It takes the place of Godot's flat light on what the sun does not reach, and dims the sky's
// reflection where no sky can be seen. A few looks into one 3D texture. Where the volume ends, on the
// lowest quality, or before the light has been worked out, Godot's own light comes back by itself.
//
// Smoke, dust and other things with no surface: `vec3 look_air(vec3 p)` is the light at a place in the
// world, sun and all: multiply their color by it (unshaded).

global uniform sampler3D light_box : filter_linear, repeat_disable;
global uniform sampler3D light_paint : filter_linear, repeat_disable;     // what stands in each metre: its color (root), 1
global uniform float light_on;
global uniform vec4 light_sun;               // rgb: the sun's light. w: 1 = mirrors show the houses, 0 = the cheap way (lowest quality)
global uniform vec4 light_from_sun;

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
	float sky_seen = clamp(air.r / max(air.a, 0.02) * 2.2, 0.0, 1.0);
	rad = vec4(irr.rgb, (1.0 - sky_seen) * here);
	if (light_sun.w > 0.5) {
		vec3 r = reflect(eye, n);
		rad.rgb = light_from(at + r * 1.2, normalize(mix(r, n, rough * 0.5)));
	}
}

// What a mirror shows along r, seen from `at`: the houses that stand there, a metre at a time, each side
// in its own light, and the holes in them too. rgb: their brightness, a: how much of the sky they hide.
// Open streets are crossed in a few jumps, so a mirror costs about as much as two more textures.
const vec3 LIGHT_STREET = vec3(0.16, 0.155, 0.15);
vec4 look_along(vec3 at, vec3 r) {
	vec3 s = vec3(r.x < 0.0 ? -1.0 : 1.0, r.y < 0.0 ? -1.0 : 1.0, r.z < 0.0 ? -1.0 : 1.0);
	vec3 d = s * max(abs(r), vec3(1e-4));
	vec3 inv = 1.0 / d;
	vec3 up = s * 0.5 + 0.5;
	float street = d.y < 0.0 ? -at.y * inv.y : 1e5;
	float t = 0.8, best = 0.0;
	vec3 hit = at;
	for (int i = 0; i < 40; i++) {
		vec3 q = at + d * t;
		vec2 side = abs(q.xz - LIGHT_CELLS.xz * 0.5) - LIGHT_CELLS.xz * 0.5;
		if (t >= street || max(max(side.x, side.y), q.y - LIGHT_CELLS.y) > -0.01) break;
		float jump = texelFetch(light_box, ivec3(q) + ivec3(0, 0, 6 * int(LIGHT_CELLS.z)), 0).b * 63.75;      // metres
		if (jump > 1.0) {                       // nothing stands that many metres round: to the end of them
			vec3 far = (floor(q * 0.5) * 2.0 + mix(vec3(2.0 - jump), vec3(jump), up) - at) * inv;
			t = max(t, min(far.x, min(far.y, far.z))) + 0.03;
			continue;
		}
		float here = textureLod(light_paint, q / LIGHT_CELLS, 0.0).a;
		if (here > best) { best = here; hit = q; }
		if (best > 0.6) break;
		t += here > 0.05 ? 0.35 : 0.7;
	}
	if (best < 0.3) {
		if (street > 400.0 || t < street) return vec4(0.0);
		vec3 q = at + d * street + vec3(0.0, 0.7, 0.0);
		vec4 air = light_face(q, 6.0), y = light_face(q, 2.0);
		vec3 e = exp2(y.rgb * 11.0 / max(y.a, 0.02) - 8.5) * step(0.05, y.a) + light_sun.rgb * light_from_sun.y * air.g / max(air.a, 0.05);
		return vec4(LIGHT_STREET * e, 1.0);
	}
	// which of its sides is seen: those with air in front, the more the straighter the look
	vec3 free = vec3(
		1.0 - textureLod(light_paint, (hit - vec3(s.x, 0.0, 0.0)) / LIGHT_CELLS, 0.0).a,
		1.0 - textureLod(light_paint, (hit - vec3(0.0, s.y, 0.0)) / LIGHT_CELLS, 0.0).a,
		1.0 - textureLod(light_paint, (hit - vec3(0.0, 0.0, s.z)) / LIGHT_CELLS, 0.0).a);
	vec3 n = normalize(-s * (free * free * abs(d) + 1e-3));
	vec4 paint = textureLod(light_paint, hit / LIGHT_CELLS, 0.0);
	vec3 color = paint.rgb / max(paint.a, 0.05);
	vec3 q = hit + n * 1.1;
	vec4 air = light_face(q, 6.0);
	vec3 e = light_from(q, n) + light_sun.rgb * max(dot(n, light_from_sun.xyz), 0.0) * air.g / max(air.a, 0.05);
	return vec4(color * color * e, smoothstep(0.3, 0.55, best));
}

// As look_light, for a clear mirror. lift: metres off the surface from which it looks: a pane stands in
// a wall and has to look past it, water lies in the open.
void look_mirror(vec3 p, vec3 n, vec3 flat_n, vec3 eye, float off, float lift, out vec4 irr, out vec4 rad) {
	irr = vec4(0.0);
	rad = vec4(0.0);
	float here = light_here(p - LIGHT_CORNER);
	if (here <= 0.0) return;
	vec3 at;
	vec4 air;
	light_place(p, flat_n, eye, off, at, air);
	irr = vec4(light_from(at, n), here);
	if (light_sun.w > 0.5) rad = look_along(p - LIGHT_CORNER + flat_n * lift, reflect(eye, n));
	else rad = vec4(irr.rgb, 1.0 - clamp(air.r / max(air.a, 0.02) * 2.2, 0.0, 1.0));
	rad.a *= here;
}

// The light in the air at p (world), from all sides, the sun's own with it.
vec3 look_air(vec3 p) {
	vec3 at = p - LIGHT_CORNER;
	float here = light_here(at);
	vec4 air = light_face(at, 6.0);
	vec3 all = (light_from(at, vec3(0.0, 1.0, 0.0)) + light_from(at, vec3(0.7071, 0.0, 0.7071)) + light_from(at, vec3(-0.7071, 0.0, -0.7071))) / 3.0;
	all += light_sun.rgb * 0.28 * clamp(air.g / max(air.a, 0.05), 0.0, 1.0);
	return mix(vec3(0.42, 0.44, 0.50) + light_sun.rgb * 0.16, all, here * step(0.05, air.a));
}

#include "res://fx/dust.gdshaderinc"
#define LOOK_LIGHT_N(FLAT) { \
	mat3 light_view = mat3(INV_VIEW_MATRIX); \
	float light_dust = dust_lies((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, light_view * (FLAT)); \
	if (light_dust > 0.0) { ALBEDO = mix(ALBEDO, DUST_TONE, light_dust); ROUGHNESS = mix(ROUGHNESS, 0.95, light_dust); METALLIC *= 1.0 - light_dust; } \
	look_light((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, light_view * NORMAL, light_view * (FLAT), light_view * normalize(VERTEX), length(VERTEX), ROUGHNESS, IRRADIANCE, RADIANCE); }
#define LOOK_LIGHT LOOK_LIGHT_N(NORMAL)
#define LOOK_MIRROR_N(FLAT) { \
	mat3 light_view = mat3(INV_VIEW_MATRIX); \
	look_mirror((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, light_view * NORMAL, light_view * (FLAT), light_view * normalize(VERTEX), length(VERTEX), 1.0, IRRADIANCE, RADIANCE); }
#define LOOK_WATER_N(FLAT) { \
	mat3 light_view = mat3(INV_VIEW_MATRIX); \
	look_mirror((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, light_view * NORMAL, light_view * (FLAT), light_view * normalize(VERTEX), length(VERTEX), 0.05, IRRADIANCE, RADIANCE); }
