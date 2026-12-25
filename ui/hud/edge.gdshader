shader_type canvas_item;
render_mode unshaded;
// The rim of the picture flares when the exo is hurt. Reads no picture: next to nothing to draw.

uniform float amount = 0.0;
uniform vec2 side = vec2(0.0);
uniform vec3 tint : source_color = vec3(0.52, 0.020, 0.012);

void fragment() {
	vec2 c = (UV - 0.5) * 2.0;
	float d = length(pow(abs(c), vec2(2.4)));
	float lean = max(dot(normalize(c + 0.0001), side), 0.0);
	float rim = smoothstep(0.72, 1.55, d + lean * 0.34);
	COLOR = vec4(tint, rim * amount * 0.86);
}
