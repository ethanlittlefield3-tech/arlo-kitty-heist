shader_type particles;
render_mode keep_data;
// Every cloud in the game (dust, smoke, fire, spray) lives in one system, so they sort among each other
// and cost one draw. fx.gd packs a puff's numbers where its turn and size would stand (see `_puff`).

uniform vec3 wind = vec3(0.5, 0.05, -0.3);
uniform sampler2D curl : repeat_enable, filter_linear;

void start() {
	USERDATA1 = vec4(TRANSFORM[0].xyz, 0.0);       // size at first, size at last, seconds | age
	USERDATA2 = vec4(TRANSFORM[1].xyz, CUSTOM.x);  // drag, lift, sheet (10 more: it loops) | heat
	USERDATA3 = vec4(TRANSFORM[2].xyz, CUSTOM.w);  // first frame, frames a life, turning | angle
	USERDATA4 = COLOR;
	USERDATA5 = vec4(CUSTOM.y, CUSTOM.z, 0.0, 0.0); // how much the wind takes it, the floor under it
	TRANSFORM[0] = vec4(0.0001, 0.0, 0.0, 0.0);
	TRANSFORM[1] = vec4(0.0, 0.0001, 0.0, 0.0);
	TRANSFORM[2] = vec4(0.0, 0.0, 0.0001, 0.0);
}

void process() {
	USERDATA1.w += DELTA;
	float t = USERDATA1.w / USERDATA1.z;
	if (t >= 1.0) {
		ACTIVE = false;
	} else {
		bool loops = USERDATA2.z >= 9.5;
		float sheet = loops ? USERDATA2.z - 10.0 : USERDATA2.z;
		VELOCITY *= exp(-USERDATA2.x * DELTA);
		VELOCITY.y += USERDATA2.y * DELTA;
		vec2 swirl = textureLod(curl, TRANSFORM[3].xz * 0.021 + vec2(TIME * 0.013), 0.0).xy * 2.0 - 1.0;
		VELOCITY += (vec3(swirl.x, 0.0, swirl.y) * 1.6 + wind - VELOCITY * vec3(1.0, 0.0, 1.0)) * USERDATA5.x * min(DELTA * 0.9, 1.0) * smoothstep(0.1, 0.5, t);
		float open = 1.0 - pow(1.0 - t, 3.0);
		float s = mix(USERDATA1.x, USERDATA1.y, open);
		// It rolls over the ground instead of sinking into it.
		float low = USERDATA5.y + s * 0.26;
		if (TRANSFORM[3].y < low) {
			TRANSFORM[3].y = mix(TRANSFORM[3].y, low, min(DELTA * 8.0, 1.0));
			VELOCITY.y = max(VELOCITY.y, 0.0);
		}
		TRANSFORM[0].x = s;
		TRANSFORM[1].y = s;
		TRANSFORM[2].z = s;
		USERDATA3.w += USERDATA3.z * DELTA * (1.0 - open * 0.7);
		float frame = USERDATA3.x + USERDATA3.y * (loops ? t : pow(t, 0.72));
		float fade = loops ? smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.45, 1.0, t)) : 1.0 - smoothstep(0.82, 1.0, t);
		CUSTOM = vec4(loops ? mod(frame, 64.0) : min(frame, 62.9), sheet, USERDATA2.w, USERDATA3.w);
		COLOR = vec4(USERDATA4.rgb, USERDATA4.a * fade);
	}
}
