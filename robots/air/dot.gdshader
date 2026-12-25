shader_type spatial;
// A small burning dot that faces the camera: the end of the laser, a rocket's flame.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec3 heart : source_color = vec3(1.0, 0.5, 0.35);
uniform vec3 edge : source_color = vec3(1.0, 0.05, 0.02);
uniform float power = 4.0;
uniform float least = 0.004;         // never smaller than this share of the distance
instance uniform float level = 1.0;

void vertex() {
	float s = max(length(MODEL_MATRIX[0].xyz), length(CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz) * least);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

void fragment() {
	float r = 1.0 - clamp(length(UV * 2.0 - 1.0), 0.0, 1.0);
	ALBEDO = (edge * r * r * 0.7 + heart * smoothstep(0.55, 0.9, r)) * power * level;
}
