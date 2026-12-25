shader_type spatial;
// Blades of grass, a triangle each: dark at the foot, light at the tip. They lean in the wind, shake
// from a bang and lie down under the exo's feet. Far away they shrink into the lawn's own picture.
render_mode world_vertex_coords, cull_disabled, specular_disabled, diffuse_burley;
#include "res://city/life/wind.gdshaderinc"
#include "res://look/light.gdshaderinc"

uniform vec3 who = vec3(0.0, -100.0, 0.0);      // the exo's feet
uniform float ground = 0.14;
varying vec3 tone;

void vertex() {
	float up = UV.y;
	vec3 at = vec3(VERTEX.x, ground, VERTEX.z);
	float near = 1.0 - smoothstep(30.0, 44.0, distance(at, CAMERA_POSITION_WORLD));
	float down = smoothstep(1.5, 0.4, distance(at.xz, who.xz)) * step(abs(who.y - ground), 0.8);
	float wind = sin(TIME * 1.6 - at.x * 0.45 - at.z * 0.2) * 0.5 + 0.5;
	float quick = sin(TIME * 5.1 + at.x * 2.7 + at.z * 3.9);
	vec3 push = vec3(0.085 * wind + 0.02 * quick, 0.0, 0.035 * wind) + shaken(at) * 0.8 * vec3(1.0, 0.0, 1.0);
	push.xz += normalize(at.xz - who.xz + 0.001) * down * 0.22;
	VERTEX.xz += push.xz * up;
	VERTEX.y = mix(ground, VERTEX.y, near * (1.0 - 0.72 * down)) - min(dot(push.xz, push.xz), 0.06) * up;
	NORMAL = normalize(vec3(0.0, 1.0, 0.0) + push * 0.8);
	tone = COLOR.rgb * mix(0.34, 1.0, up);
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = tone;
	BACKLIGHT = tone * 0.6;
	ROUGHNESS = 0.9;
	LOOK_LIGHT;
}
