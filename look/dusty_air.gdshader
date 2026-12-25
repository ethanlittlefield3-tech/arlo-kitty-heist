shader_type fog;
// The air of the block. In the open it is clear. Where a roof keeps the wind out (the station, the
// building site, a flat whose wall has just gone) dust hangs in it, and the sun draws its shafts there.
// How closed in a place is, and how bright its air is without the sun, comes from the light volume.
#include "res://look/light.gdshaderinc"

uniform float dust = 0.012;                     // how thick it is in a closed room: so much of the light is caught in a metre
uniform vec3 color : source_color = vec3(0.95, 0.88, 0.80);
uniform float veil = 0.5;                       // how much of the room's own light the dust shows: less keeps the dark corners dark and the shafts clear

void fog() {
	vec3 at = WORLD_POSITION - LIGHT_CORNER;
	float here = light_here(at) * step(0.0, at.y);
	float thick = 0.0;
	vec3 glow = vec3(0.0);
	if (here > 0.0) {
		vec4 air = light_face(at, 6.0);
		float open = clamp(air.r / max(air.a, 0.05), 0.0, 1.0);
		thick = dust * here * smoothstep(0.05, 0.4, air.a) * (1.0 - smoothstep(0.04, 0.42, open));
		if (thick > 0.0005) {
			glow = (light_from(at, vec3(0.0, 1.0, 0.0)) + light_from(at, vec3(0.0, -1.0, 0.0)) + light_from(at, vec3(0.7071, 0.0, 0.7071)) + light_from(at, vec3(-0.7071, 0.0, -0.7071))) * 0.25 * veil;
			// Godot keeps this light in steps (511 for red and green, 255 for blue) and rounds down: without
			// a step's worth of noise thin air would lose most of it, blue first, and turn olive
			float even = fract(sin(dot(WORLD_POSITION, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
			glow = color * glow + even * vec3(1.0 / 511.0, 1.0 / 511.0, 1.0 / 255.0) / thick;
		}
	}
	DENSITY = thick;
	ALBEDO = color;
	EMISSION = glow;
}
