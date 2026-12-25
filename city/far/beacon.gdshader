shader_type spatial;
// Flashing lamps of the cars that close the streets beyond the field: a halo that always faces the
// camera, or a pool of light on the road (INSTANCE_CUSTOM.y = 1). Added to the picture, no real light.
// INSTANCE_CUSTOM: x = when it flashes (0..1), z = turns of that a second.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, world_vertex_coords;

varying float on;
varying flat float pool;

void vertex() {
	float t = fract(TIME * INSTANCE_CUSTOM.z + INSTANCE_CUSTOM.x);
	on = smoothstep(0.0, 0.03, t) * (1.0 - smoothstep(0.10, 0.17, t)) + smoothstep(0.20, 0.23, t) * (1.0 - smoothstep(0.32, 0.44, t));
	pool = INSTANCE_CUSTOM.y;
	if (pool < 0.5) {
		vec3 c = MODEL_MATRIX[3].xyz; float r = length(MODEL_MATRIX[0].xyz);
		vec3 x = INV_VIEW_MATRIX[0].xyz, y = INV_VIEW_MATRIX[1].xyz;
		VERTEX = c + (x * (UV.x - 0.5) + y * (0.5 - UV.y)) * r + normalize(CAMERA_POSITION_WORLD - c) * 0.35;
	}
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float f = max(0.0, 1.0 - d);
	float halo = pow(f, 4.0) * 1.7 + smoothstep(0.88, 0.96, f) * 9.0;
	ALBEDO = COLOR.rgb * on * mix(halo, f * f * 0.45, pool);
}
