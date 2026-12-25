// Light from the light volume (look/light_volume.gd), for any material that stands in the block:
//
//   #include "res://look/light.gdshaderinc"
//   void fragment() { ...; LOOK_LIGHT; }        // as the last line, once NORMAL and ROUGHNESS are set
//
// It takes the place of Godot's flat light on what the sun does not reach, and dims the sky's
// reflection where no sky can be seen. Three or four looks into one 3D texture. Where the volume
// ends, or on the lowest quality, Godot's own light comes back by itself.

global uniform sampler3D light_box : filter_linear, repeat_disable;
global uniform float light_on;

const vec3 LIGHT_CELLS = vec3(240.0, 80.0, 240.0);
const vec3 LIGHT_CORNER = vec3(-120.0, 0.0, -120.0);

// at: metres from the volume's corner. face: +x -x +y -y +z -z, 6 = (sky seen, sun seen).
// Where a wall runs through a cell all of it is 0, so dividing by a leaves the wall's far side out.
vec4 light_face(vec3 at, float face) {
	return textureLod(light_box, vec3(at.xy / LIGHT_CELLS.xy, (clamp(at.z, 0.5, LIGHT_CELLS.z - 0.5) + face * LIGHT_CELLS.z) / (LIGHT_CELLS.z * 7.0)), 0.0);
}

vec3 light_from(vec3 at, vec3 n) {
	vec3 q = n * n;
	vec4 x = light_face(at, n.x > 0.0 ? 0.0 : 1.0), y = light_face(at, n.y > 0.0 ? 2.0 : 3.0), z = light_face(at, n.z > 0.0 ? 4.0 : 5.0);
	float k = 11.0 / max(x.a, 0.01);
	return exp2(x.rgb * k - 8.5) * q.x + exp2(y.rgb * k - 8.5) * q.y + exp2(z.rgb * k - 8.5) * q.z;
}

// p, n, flat_n in the world. irr: what to write to IRRADIANCE, rad: to RADIANCE.
void look_light(vec3 p, vec3 n, vec3 flat_n, vec3 eye, float rough, out vec4 irr, out vec4 rad) {
	irr = vec4(0.0);
	rad = vec4(0.0);
	if (light_on < 0.5) return;
	vec3 at = p - LIGHT_CORNER + flat_n * 0.75;
	vec2 side = abs(at.xz - LIGHT_CELLS.xz * 0.5) - LIGHT_CELLS.xz * 0.5;
	float here = 1.0 - clamp(max(max(side.x, side.y), at.y - LIGHT_CELLS.y) / 3.0 + 1.0, 0.0, 1.0);
	if (here <= 0.0) return;
	vec4 air = light_face(at, 6.0);
	if (air.a < 0.08) {                         // inside something thick: look further out
		at += flat_n * 0.8;
		air = light_face(at, 6.0);
	}
	irr = vec4(light_from(at, n), here);
	// what a surface mirrors: the sky only as far as some of it can be seen from here
	vec3 r = reflect(eye, n);
	float sky_seen = clamp(air.r / max(air.a, 0.02) * 2.2, 0.0, 1.0);
	rad = vec4(light_from(at + r * 1.2, normalize(mix(r, n, rough * 0.5))), (1.0 - sky_seen) * here);
}

#define LOOK_LIGHT_N(FLAT) { \
	mat3 light_view = mat3(INV_VIEW_MATRIX); \
	look_light((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, light_view * NORMAL, light_view * (FLAT), light_view * normalize(VERTEX), ROUGHNESS, IRRADIANCE, RADIANCE); }
#define LOOK_LIGHT LOOK_LIGHT_N(NORMAL)
