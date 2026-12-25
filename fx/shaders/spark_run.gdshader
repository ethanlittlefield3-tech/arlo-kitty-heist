shader_type particles;
render_mode keep_data, disable_velocity;
// Sparks: glowing drops of steel that arc, stretch with their speed, skip off the ground and cool from white to red.

void start() {
	USERDATA1 = vec4(TRANSFORM[0].xyz, -TRANSFORM[2].z);     // seconds, width, how far it smears | age
	USERDATA2 = vec4(TRANSFORM[1].xyz, 0.0);     // drag, fall, bounce
	USERDATA3 = vec4(TRANSFORM[2].xyz, 0.0);     // floor, brightness
	USERDATA4 = COLOR;
	TRANSFORM[0] = vec4(0.0001, 0.0, 0.0, 0.0);
	TRANSFORM[1] = vec4(0.0, 0.0001, 0.0, 0.0);
	TRANSFORM[2] = vec4(0.0, 0.0, 0.0001, 0.0);
}

void process() {
	USERDATA1.w += DELTA;
	float t = USERDATA1.w / USERDATA1.x;
	if (t >= 1.0) {
		ACTIVE = false;
	} else {
		float left = min(DELTA, USERDATA1.w);
		float step_ = max(0.034, left / 48.0);
		for (int i = 0; i < 48 && left > 0.0001; i++) {
			float d = min(left, step_);
			left -= d;
			VELOCITY *= exp(-USERDATA2.x * d);
			VELOCITY.y -= USERDATA2.y * d;
			TRANSFORM[3].xyz += VELOCITY * d;
			if (TRANSFORM[3].y <= USERDATA3.x + 0.02 && VELOCITY.y < 0.0) {
				TRANSFORM[3].y = USERDATA3.x + 0.02;
				VELOCITY = vec3(VELOCITY.x * 0.6, -VELOCITY.y * USERDATA2.z, VELOCITY.z * 0.6);
			}
		}
		TRANSFORM[1] = vec4(VELOCITY * USERDATA1.z + vec3(0.0, 0.004, 0.0), 0.0);
		TRANSFORM[0] = vec4(USERDATA1.y, 0.0, 0.0, 0.0);
		float cool = (1.0 - t) * (USERDATA4.a > 0.9 ? smoothstep(0.0, 0.25, t) : 1.0);     // motes and streaks come softly
		CUSTOM = vec4(cool, USERDATA3.y * cool * (0.75 + 0.5 * fract(sin(float(INDEX) * 12.9 + floor(TIME * 40.0)) * 437.5)), float(INDEX % uint(4)), 0.0);
		COLOR = USERDATA4;
	}
}
