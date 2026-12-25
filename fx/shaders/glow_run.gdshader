shader_type particles;
render_mode keep_data;
// Flashes, rings and discs of light that open and are gone.

void start() {
	USERDATA1 = vec4(TRANSFORM[0].xyz, -CUSTOM.y);    // size at first, size at last, seconds | age
	USERDATA2 = vec4(TRANSFORM[1].xyz, 0.0);    // the way it faces; nothing: it faces the eye
	USERDATA3 = vec4(TRANSFORM[2].xyz, CUSTOM.x); // picture, angle, brightness | how it dies
	USERDATA4 = COLOR;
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
		float s = mix(USERDATA1.x, USERDATA1.y, 1.0 - pow(1.0 - t, 3.0));
		TRANSFORM[0] = vec4(s, 0.0, 0.0, 0.0);
		TRANSFORM[1] = vec4(USERDATA2.xyz, 0.0);
		TRANSFORM[2] = vec4(0.0, 0.0, s, 0.0);
		CUSTOM = vec4(USERDATA3.x, USERDATA3.y, USERDATA3.z * pow(1.0 - t, USERDATA3.w), t);
		COLOR = USERDATA4;
	}
}
