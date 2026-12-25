shader_type spatial;
// The smear of a fast rotor: a see-through disc with soft spokes. `level` 0 (standing) .. 1 (full speed).
render_mode cull_disabled, shadows_disabled, depth_draw_never, specular_disabled;

uniform vec3 colour : source_color = vec3(0.30, 0.29, 0.28);
uniform float spokes = 5.0;
instance uniform float level = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float smear = 0.5 + 0.5 * sin(a * spokes + r * 3.0 + TIME * 31.0);
	float ring = smoothstep(1.0, 0.965, r) * smoothstep(0.12, 0.24, r);
	float tips = smoothstep(0.86, 0.90, r) * smoothstep(0.96, 0.93, r);
	ALBEDO = mix(colour, vec3(0.75, 0.72, 0.66), tips * 0.6);
	ROUGHNESS = 0.9;
	ALPHA = ring * level * (0.16 + 0.20 * smear + 0.42 * tips);
}
