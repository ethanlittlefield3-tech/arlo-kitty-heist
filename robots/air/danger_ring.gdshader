shader_type spatial;
// The ring of danger_ring.gd. UV.x: 0 in the middle .. 1 on the rim. UV2.x: 0 on the disc, above 0 on
// the low wall that stands on the rim.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec3 colour : source_color = vec3(1.0, 0.10, 0.04);
uniform float energy = 2.6;

instance uniform float full = 0.0;   // 0 just called .. 1 it is here
instance uniform float fade = 1.0;
instance uniform float wide = 3.0;   // metres, so the lines are as thick on every ring

void fragment() {
	float m = UV.x * wide;
	float edge = fwidth(m) + 0.001;
	// The rim, and the part that has filled up from the middle.
	float rim = smoothstep(wide - 0.16 - edge, wide - 0.16 + edge, m);
	float fill = 1.0 - smoothstep(full * wide - edge, full * wide + edge, m);
	float front = fill * smoothstep(full * wide - 0.55, full * wide, m);
	float disc = rim + fill * 0.10 + front * 0.55;
	float wall = pow(1.0 - UV2.x, 2.2) * (0.25 + 0.75 * full);
	float on = UV2.x > 0.0 ? wall : disc;
	ALBEDO = colour * energy;
	ALPHA = clamp(on * fade, 0.0, 1.0);
}
