// Where somebody came down on a net or an awning (CityNet): it goes down there and swings back.
uniform vec4 dents[4];                            // where, and how deep
uniform float dent_age[4];                        // seconds since

float dented(vec3 p) {
	float y = 0.0;
	for (int i = 0; i < 4; i++) {
		if (dent_age[i] > 3.0) continue;
		vec3 d = p - dents[i].xyz; d.y *= 0.5;
		y -= dents[i].w * exp(-dot(d, d) * 0.28) * exp(-dent_age[i] * 3.6) * cos(dent_age[i] * 15.0);
	}
	return y;
}
