shader_type canvas_item;
render_mode unshaded;
// Half of some words: what lies on one side of a crack that runs through them.

uniform float side = 1.0;          // 1 keeps the upper half, -1 the lower one
uniform float line = 0.0;          // where the crack crosses the middle, pixels
uniform float lean = -0.05;

varying vec2 at;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	float x = at.x / 44.0;
	float jag = mix(hash(floor(x)), hash(floor(x) + 1.0), fract(x)) * 26.0 - 13.0;
	float d = (at.y - line - at.x * lean - jag) * side;
	COLOR.a *= 1.0 - smoothstep(-1.0, 0.0, d);
}
