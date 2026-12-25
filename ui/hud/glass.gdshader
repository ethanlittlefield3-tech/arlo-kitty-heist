shader_type canvas_item;
render_mode unshaded, blend_add;
// Dust and wiped smears on the helmet's glass. One sees them only against the light. (The effects thread's.)

#include "opening.gdshaderinc"

uniform sampler2D smear : filter_linear_mipmap, repeat_disable;
uniform vec3 sun = vec3(0.0, 0.0, -1.0);       // toward the sun, seen from the eye
uniform vec3 sun_color : source_color = vec3(1.0, 0.74, 0.46);
uniform float seen = 0.0;                      // 0 behind a building, 1 free
uniform vec2 reach = vec2(1.0);                // tangent of half the view, x and y
uniform vec2 drift = vec2(0.0);                // how far the helmet hangs behind, in half heights, y down
uniform float grime = 0.0;                     // more dust after something big came down
uniform float big = 1.0;

void fragment() {
	vec2 n = (UV * 2.0 - 1.0) * vec2(1.0, -1.0);
	float aspect = reach.x / reach.y;
	float d = opening(vec2(n.x * aspect - drift.x, n.y + drift.y), aspect, big);
	vec3 ray = normalize(vec3(n * reach, -1.0));
	float c = max(dot(ray, sun), 0.0);
	float glare = pow(c, 40.0) * 1.1 + pow(c, 7.0) * 0.32 + c * 0.03;
	vec3 t = texture(smear, UV - drift * vec2(0.5 / aspect, 0.5)).rgb;
	float film = t.b * 0.20 + t.g * 0.34 + t.r * (0.55 + 0.6 * grime) + grime * 0.30 * t.b;
	vec3 lit = sun_color * glare * film * seen + vec3(0.88, 0.80, 0.68) * (t.r * 0.035 + grime * (t.r * 0.10 + t.g * 0.17 + t.b * 0.24));
	COLOR = vec4(lit * smoothstep(0.002, -0.002, d), 1.0);
}
