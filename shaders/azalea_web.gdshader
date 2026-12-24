shader_type canvas_item;

// Uma teia esticada entre dois postes (plano docs/plans/2026-12-24-johto.md, J4; AzaleaWebView põe os uniformes). Quatro fios em
// alturas diferentes, com barriga entre os nós, e fios verticais; `m` é o ponto puxado (o jogador, ou o meio). Tudo em px de arte
// relativos ao meio da teia, no chão. A teia pronta tem orvalho e um brilho roxo que corre; a frouxa é cinza e caída.

uniform vec2 a = vec2(-59.0, 0.0);
uniform vec2 b = vec2(59.0, 0.0);
uniform vec2 m = vec2(0.0);
uniform vec2 size = vec2(120.0, 120.0); // meia largura e meia altura do quadro
uniform float slack = 0.0; // 0 pronta, 1 frouxa
uniform float tense = 0.0; // 0 a 1: quanto está puxada
uniform float shake = 0.0;
uniform bool cut = false;

const float TOP[4] = float[4](40.0, 29.0, 17.0, 6.0); // onde a seda abraça o poste
const float BODY[4] = float[4](20.0, 15.0, 10.0, 5.0); // onde abraça o corpo
const vec4 INK = vec4(0.05, 0.08, 0.10, 0.62);

float hash(float n) {
	return fract(sin(n * 91.7) * 4375.85);
}

void side(vec2 p, vec2 s, vec2 e, float from, float total, float t, inout vec4 col) {
	float run = e.x - s.x;
	if (abs(run) < 2.0) return;
	float u = (p.x - s.x) / run;
	if (u < 0.0 || u > 1.0) return;
	float len = length(e - s);
	float along = from + (from < 1.0 ? u : 1.0 - u) * len;
	if (from >= 1.0) along = from + (1.0 - u) * len;
	float k = along / total; // 0 a 1 na teia inteira
	float ground = mix(s.y, e.y, u);
	float high = ground - p.y;
	float slope = abs((e.y - s.y) / run);
	float knot = fract(along / 13.0);
	float cell = floor(along / 13.0);
	float gone = min(k, 1.0 - k) / 0.24;
	if (cut && gone > 1.0) return;
	float hs[4];
	for (int i = 0; i < 4; i++) {
		float h = mix(TOP[i], mix(TOP[i], BODY[i], tense), u);
		h -= sin(3.1416 * knot) * 1.8 * (1.0 - tense * 0.6);
		h -= slack * 4.0 * k * (1.0 - k) * (6.0 + float(3 - i) * 2.5);
		h += shake * sin(k * 18.0 + t * 40.0) * 5.0 * sin(3.1416 * k);
		if (cut) h *= 1.0 - gone * gone;
		hs[i] = max(h, 1.0);
	}
	// Sombra no chão.
	if (abs(high + 1.0) < 1.0 && mod(p.x + p.y, 2.0) < 1.0 && col.a == 0.0) col = vec4(0.05, 0.08, 0.10, 0.45);
	vec3 light = mix(vec3(0.93, 0.97, 1.0), vec3(0.50, 0.55, 0.60), max(slack, cut ? 1.0 : 0.0));
	vec3 low = mix(vec3(0.74, 0.70, 0.95), vec3(0.34, 0.38, 0.44), max(slack, cut ? 1.0 : 0.0));
	if (high < hs[0] && high > hs[3] && (knot * 13.0 < 1.0)) col = vec4(low, 0.95);
	for (int i = 0; i < 4; i++) {
		float d = high - hs[i];
		float w = 0.5 + slope * 0.5;
		if (abs(d) <= w) {
			col = vec4(i == 0 || tense > 0.5 ? light : mix(light, low, float(i) * 0.25), 1.0);
			if (slack < 0.1 && !cut && fract(along / 58.0 - t * 0.8 + float(i) * 0.13) < 0.10) col = vec4(0.86, 0.50, 1.0, 1.0);
		} else if (d < -w && d >= -w - 1.0 && col.a < 0.9) col = INK;
	}
	if (slack > 0.1 || cut) return;
	// Orvalho nos nós.
	for (int i = 0; i < 4; i++) {
		float key = hash(cell * 7.0 + float(i) + from);
		vec2 q = vec2(knot * 13.0 - 1.0, high - hs[i] + 2.0);
		if (key > 0.45 && abs(q.x) < 1.6 && abs(q.y) < 1.6) {
			float wink = step(0.72, fract(t * 0.5 + key * 7.0));
			col = vec4(q.x < 0.0 && q.y > 0.0 ? vec3(1.0) : mix(vec3(0.42, 0.86, 0.90), vec3(0.80, 1.0, 0.98), wink), 1.0);
		}
	}
}

void fragment() {
	vec2 p = floor((UV - 0.5) * 2.0 * size) + 0.5;
	float t = floor(TIME * 12.0) / 12.0;
	float la = length(m - a);
	float lb = length(b - m);
	vec4 col = vec4(0.0);
	side(p, a, m, 0.0, la + lb, t, col);
	side(p, b, m, 1.0 + la, la + lb + 1.0, t, col);
	COLOR = col;
}
