shader_type spatial;
// The air round a gravity puck: light bends towards it, as it does round something far too heavy.
// The mesh is a ball of radius 1; `shell` 1 turns it into the wave of the burst, bent only at its rim.
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D picture : hint_screen_texture, repeat_disable, filter_linear;

instance uniform float power = 1.0;
instance uniform float shell = 0.0;
instance uniform vec3 tint : source_color = vec3(0.36, 0.78, 1.0);

varying flat vec3 mid;
varying flat vec2 mid_uv;
varying flat float size;

void vertex() {
	vec4 m = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	mid = m.xyz;
	size = length(MODELVIEW_MATRIX[0].xyz);
	vec4 c = PROJECTION_MATRIX * m;
	mid_uv = c.xy / max(c.w, 0.001) * 0.5 + 0.5;
}

void fragment() {
	// How far this line of sight passes from the middle: 0 through it, 1 at the rim.
	float b = clamp(length(cross(normalize(VERTEX), mid)) / size, 0.0, 1.0);
	float pull = 0.15 / max(b, 0.12) * smoothstep(1.0, 0.4, b) * smoothstep(0.1, 0.3, b);
	float wave = -0.16 * smoothstep(0.62, 0.9, b) * smoothstep(1.0, 0.93, b);
	float bend = mix(pull, wave, shell) * power;
	vec2 to = (mid_uv - SCREEN_UV) / max(b, 0.05);
	vec3 col = texture(picture, SCREEN_UV + to * bend).rgb;
	// Red bends less than blue: a thin edge of colour.
	col.b = texture(picture, SCREEN_UV + to * bend * 1.12).b;
	float ring = exp(-pow(abs(b - 0.34) * 34.0, 2.0)) * (1.0 - shell);
	float rim = pow(b, mix(7.0, 18.0, shell)) * smoothstep(1.0, 0.97, b);
	float dark = 1.0 - 0.45 * power * smoothstep(0.62, 0.3, b) * (1.0 - shell);
	ALBEDO = col * dark + tint * (ring * 2.2 + rim * mix(0.25, 1.6, shell)) * power;
	ALPHA = smoothstep(1.0, 0.94, b);
}
