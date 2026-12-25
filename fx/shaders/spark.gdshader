shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords, fog_disabled;

uniform sampler2D shapes : filter_linear_mipmap, repeat_disable;
varying flat vec3 tone;
varying flat vec2 cell;

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec3 along = MODEL_MATRIX[1].xyz;
	float width = MODEL_MATRIX[0].x;
	vec3 to_eye = CAMERA_POSITION_WORLD - mid;
	float dist = length(to_eye);
	// Never thinner than about a pixel, or it flickers: fainter instead.
	float wide = max(width, dist * 0.0011);
	float faint = width / wide;
	float len = max(length(along), wide * 1.6);
	along = normalize(along) * len;
	vec3 side = normalize(cross(along, to_eye)) * wide;
	VERTEX = mid + side * (UV.x - 0.5) * 2.0 + along * (0.5 - UV.y);
	float hot = INSTANCE_CUSTOM.x;
	tone = mix(vec3(1.0, 0.16, 0.03), mix(vec3(1.0, 0.5, 0.14), vec3(1.0, 0.9, 0.7), smoothstep(0.55, 1.0, hot)), smoothstep(0.05, 0.6, hot));
	tone = mix(tone, vec3(1.0), COLOR.a) * COLOR.rgb * INSTANCE_CUSTOM.y * faint;
	cell = vec2(mod(INSTANCE_CUSTOM.z, 2.0), floor(INSTANCE_CUSTOM.z / 2.0)) * 0.5;
}

void fragment() {
	vec4 s = texture(shapes, cell + clamp(UV, 0.01, 0.99) * 0.5);
	ALBEDO = tone * (s.r + s.g * 1.5) * s.a;
}
