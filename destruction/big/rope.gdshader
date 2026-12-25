shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// A steel cable. The mesh is 1 m high and stretched to its length; between its ends it bows and
// trembles. UV.y runs along it, UV.x round it.

instance uniform vec2 bow : instance_index(0) = vec2(0.0);      // m, in the middle
instance uniform float long : instance_index(1) = 10.0;         // m
instance uniform vec2 shiver : instance_index(2) = vec2(0.0);   // m, and where in its swing (radians)

void vertex() {
	float s = sin(PI * UV.y);
	VERTEX.xz += bow * s;
	VERTEX.x += shiver.x * (s * sin(shiver.y) + 0.45 * sin(PI * 3.0 * UV.y) * sin(shiver.y * 2.7));
}

void fragment() {
	// The strands are twisted round each other. Far away they would only flicker.
	float a = (UV.x * 6.0 + UV.y * long * 3.2) * TAU;
	float near = 1.0 - smoothstep(0.25, 0.9, fwidth(a) / PI);
	float strand = mix(0.6, 0.5 + 0.5 * sin(a), near);
	ALBEDO = mix(vec3(0.020, 0.019, 0.018), vec3(0.15, 0.145, 0.14), strand);
	METALLIC = 0.65;
	ROUGHNESS = 0.52;
}
