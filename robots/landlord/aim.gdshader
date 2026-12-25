shader_type spatial;
// Where a shell will land. The outer ring is how far it reaches; a second ring closes in on the
// middle and is there when the shell is.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

instance uniform float left = 1.0;           // 1 when it is fired, 0 when it lands
uniform vec3 fire : source_color = vec3(1.0, 0.30, 0.04);

varying vec2 flat_at;

void vertex() {
	flat_at = VERTEX.xz;
}

float band(float r, float at, float wide) {
	float soft = fwidth(r) * 1.2;
	return smoothstep(at - wide - soft, at - wide, r) * (1.0 - smoothstep(at, at + soft, r));
}

void fragment() {
	float r = length(flat_at);
	float a = atan(flat_at.y, flat_at.x);
	// The outer ring is broken in eight and turns slowly, quicker near the end.
	float turn = a / TAU * 8.0 + (1.0 - left) * (1.0 - left) * 3.0;
	float gap = smoothstep(0.06, 0.10, abs(fract(turn) - 0.5));
	float ring = band(r, 0.97, 0.045) * gap;
	float close = band(r, max(left, 0.06) * 0.92, 0.02 + 0.03 * (1.0 - left));
	float fill = (1.0 - smoothstep(0.9, 0.97, r)) * (0.04 + 0.13 * (1.0 - left)) * (0.75 + 0.25 * sin(TIME * mix(9.0, 30.0, 1.0 - left)));
	float cross_ = (1.0 - smoothstep(0.05, 0.06, r)) * 0.8;
	ALBEDO = fire * (1.0 + 0.8 * (1.0 - left));
	ALPHA = clamp(ring + close * 0.9 + fill * r + cross_, 0.0, 1.0) * smoothstep(1.0, 0.94, left);
}
