// The helmet's window, the same shape as in helmet_frame.gd (_arch and _console): below 0 is glass, above is frame.
// p: 1 is half the height of the picture, y up. big: the size of the display, 0 when there is no frame.
float opening(vec2 p, float aspect, float big) {
	if (big <= 0.0) {
		return -1.0;
	}
	p.x = abs(p.x);
	float x = aspect - 0.052;
	float d = p.x - (x - 0.012 * clamp((-0.30 - p.y) / 0.95, 0.0, 1.0));
	d = max(d, p.y - 0.962);
	d = max(d, dot(vec2(p.x - x, p.y - 0.662), vec2(0.8700, 0.4930)));
	float lip = -1.0 + 0.185 * big;
	float side = 0.79 * big;
	float sill = p.x < side + 0.115 ? lip - 0.012 * smoothstep(side, side + 0.115, p.x) : lip - 0.012 - (p.x - side - 0.115) * 2.2;
	return max(d, sill - p.y);
}
