shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// A break in the helmet's glass. COLOR.r: how far it has grown, 0 whole to 1. COLOR.g: how much sun is on it.
// (The effects thread's.)

#include "opening.gdshaderinc"

uniform sampler2D cracks : filter_linear_mipmap, repeat_disable;
uniform vec2 screen = vec2(1920.0, 1080.0);
uniform float big = 1.0;
varying flat vec2 state;
varying vec2 at;

void vertex() {
	state = COLOR.rg;
	at = (VERTEX * 2.0 / screen - 1.0) * vec2(screen.x / screen.y, -1.0);
}

void fragment() {
	vec3 t = texture(cracks, UV).rgb;
	float g = state.x;
	float open = smoothstep(g + 0.02, g - 0.05, t.g);
	float line = t.r * open;
	// the break has a bright side and a dark side
	vec2 off = vec2(0.0011, 0.0014);
	float beside = texture(cracks, UV + off).r * smoothstep(g + 0.02, g - 0.05, texture(cracks, UV + off).g);
	float r = length(fract(UV * 2.0) * 2.0 - 1.0);
	float shard = (t.b - 0.30) * smoothstep(g * 0.7, g * 0.15, r) * step(0.02, g);
	vec3 light = mix(vec3(0.70, 0.75, 0.80), vec3(1.0, 0.86, 0.68), state.y);
	float dark = clamp(beside - line * 0.6, 0.0, 1.0) * 0.5;
	float shine = line * mix(0.50, 0.78, state.y);
	vec3 c = light * (shine + max(shard, 0.0) * 0.06);
	float a = clamp(shine * 0.75 + dark + max(-shard, 0.0) * 0.10, 0.0, 1.0);
	float d = opening(at, screen.x / screen.y, big) * screen.y * 0.5;
	COLOR = vec4(c, a) * clamp(0.5 - d, 0.0, 1.0);
}
