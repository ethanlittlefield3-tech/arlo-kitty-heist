shader_type canvas_item;
render_mode unshaded;
// A soft dark edge under the words, on the left. `wide` is how far it reaches, 1 the
// whole picture; `deep` how dark it is at the edge.

uniform float amount = 0.0;
uniform float wide = 0.5;
uniform float deep = 0.86;
uniform vec3 tint : source_color = vec3(0.055, 0.045, 0.040);

void fragment() {
	float x = UV.x / max(wide, 0.01);
	float a = 1.0 - smoothstep(0.15, 1.0, x);
	a = a * deep + 0.10 * deep;
	// A little noise, or the long soft edge shows steps.
	float n = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	COLOR = vec4(tint, clamp(a + n / 160.0, 0.0, 1.0) * amount);
}
