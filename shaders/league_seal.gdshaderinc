// Estrela de gelo, faixas do dojo, olho e asas.
bool seal(vec2 p, int s) {
	vec2 a = abs(p);
	if (s == 0) {
		float k = min(a.x, abs(a.x * 0.5 - a.y * 0.866));
		float v = max(a.y, a.x * 0.866 + a.y * 0.5);
		return v < 26.0 && (k < 1.5 || (k < 7.0 && abs(v - k - 13.0) < 1.6));
	}
	if (s == 1) return (a.x + a.y < 25.0 && mod(a.x + a.y, 8.0) < 3.0) || (a.x < 27.0 && a.y < 2.0);
	if (s == 2) {
		float eye = a.y + 0.024 * a.x * a.x;
		return abs(eye - 14.0) < 2.0 || (length(a) < 8.0 && a.x > 1.0) || (a.x < 2.0 && a.y > 17.0 && a.y < 24.0);
	}
	return a.x < 28.0 && a.x > 2.0 && p.y > -a.x * 0.72 && p.y < 21.0 - a.x &&
		mod(p.y + a.x * 0.72, 7.0) < 4.0;
}
