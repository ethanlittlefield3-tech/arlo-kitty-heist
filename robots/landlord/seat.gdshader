shader_type spatial;
// The steel a support has been dragged over: scraped bare, hot where it has just been, and a tick
// for each notch it can not slide back past. UV.y runs outward, 0 at the seat's back.
render_mode specular_schlick_ggx;
#include "res://look/light.gdshaderinc"

uniform float whole = 1.85;    // metres long: the travel and the half metre behind the seat's middle
instance uniform float far = 0.0;    // how far out it has been, 0 .. 1
instance uniform float heat = 0.0;

float hash(float n) { return fract(sin(n * 91.7) * 43758.5453); }

void fragment() {
	float at = UV.y * whole - 0.5;               // metres from the seat's middle
	float x = UV.x * 2.0 - 1.0;
	float end = far * 1.35;
	// Long scratches, each with its own length and depth.
	float lane = floor(UV.x * 46.0);
	float deep = hash(lane + 3.0);
	float reach = end + 0.42 * sqrt(max(1.0 - x * x, 0.0)) - deep * 0.12;
	if (at > reach || abs(x) > 0.93) {
		discard;
	}
	float shine = 0.4 + 0.6 * hash(lane * 1.7 + floor(at * 3.0 + deep * 5.0));
	vec3 base = mix(vec3(0.07), vec3(0.5, 0.48, 0.45), shine);
	// The heat stands where it was last dragged and runs out toward the seat.
	float glow = heat * smoothstep(-0.9, 1.0, (at - reach) / 1.2 + 0.75) * (0.35 + 0.65 * deep);
	float notch = 0.0;
	for (int i = 1; i <= 2; i++) {
		float n = float(i) / 3.0;
		if (far >= n) {
			notch = max(notch, 1.0 - smoothstep(0.018, 0.035, abs(at - n * 1.35 + 0.42)));
		}
	}
	ALBEDO = base;
	METALLIC = 0.9;
	ROUGHNESS = 0.32 + 0.2 * deep;
	EMISSION = mix(vec3(1.0, 0.16, 0.02), vec3(1.0, 0.62, 0.22), glow) * pow(glow, 1.4) * 14.0 + vec3(1.0, 0.45, 0.1) * notch * 3.0;
	LOOK_LIGHT;
}
