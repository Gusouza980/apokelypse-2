shader_type canvas_item;
render_mode blend_mix, unshaded;

// Indicadores dos estados de tipo sobre o inimigo (FireFx, camada de estados; plano estados-de-tipo,
// T2). Desenho novo em pixel art (células de 2 px, contorno escuro), um quad por inimigo por vez.
// INSTANCE_CUSTOM: x = progresso 0..1, y = seed, z = sem uso, w = modo:
//   0 Encharcado: gotas que escorrem do corpo, caem e respingam no chão (quad do corpo até os pés)
//   1 Paralisia: dois raiozinhos que estalam no corpo, mudando de lugar a cada 1/15 s, e faíscas
//   2 Drenado: semente cravada no corpo com broto que balança e um cipó que abraça a barriga e pulsa

const float PX = 2.0;
// Água
const vec3 W0 = vec3(0.059, 0.184, 0.471);
const vec3 W1 = vec3(0.239, 0.545, 1.0);
const vec3 W2 = vec3(0.549, 0.792, 1.0);
const vec3 W3 = vec3(0.918, 0.969, 1.0);
// Elétrico
const vec3 E0 = vec3(0.42, 0.263, 0.0);
const vec3 E1 = vec3(1.0, 0.824, 0.102);
const vec3 E2 = vec3(1.0, 0.953, 0.416);
const vec3 E3 = vec3(1.0, 1.0, 1.0);
// Planta
const vec3 G0 = vec3(0.078, 0.251, 0.059);
const vec3 G1 = vec3(0.271, 0.698, 0.235);
const vec3 G2 = vec3(0.592, 0.890, 0.424);
const vec3 S0 = vec3(0.24, 0.14, 0.07);
const vec3 S1 = vec3(0.55, 0.36, 0.18);
const vec3 S2 = vec3(0.78, 0.58, 0.32);

varying vec4 fx;
varying vec2 size_px;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
}

float h3(float a, float b, float c) {
	return fract(sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453);
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
	return length(p - (a + ab * t));
}

void fragment() {
	float u = fx.x;
	float seed = fx.y * 997.0;
	float mode = fx.w;
	vec2 w = (UV - 0.5) * size_px;
	w = (floor(w / PX) + 0.5) * PX;
	float t = TIME;
	vec3 col = vec3(0.0);
	float a = 0.0;

	if (mode < 0.5) {
		// Gotas: 3 gotas nascem na borda do corpo em momentos diferentes, escorrem um pouco, caem
		// acelerando até os pés (base do quad) e respingam em dois pingos para os lados.
		float floor_y = size_px.y * 0.5 - 3.0;
		for (int i = 0; i < 3; i++) {
			float ph = fract(u + float(i) / 3.0 + h3(float(i), seed, 1.0) * 0.2);
			float x0 = (h3(float(i), seed, 2.0) - 0.5) * size_px.x * 0.6;
			float y0 = -size_px.y * 0.1 + h3(float(i), seed, 3.0) * 6.0;
			if (ph < 0.75) {
				float k = ph / 0.75;
				float y = y0 + (floor_y - y0) * k * k;
				vec2 d = w - vec2(x0, y);
				float st = 1.0 + k * 1.2; // estica ao cair
				vec2 e = vec2(d.x, d.y / st);
				float l = length(e);
				if (l < 3.2) { col = l > 2.1 ? W0 : (e.y < -0.5 ? W3 : W1); a = 1.0; }
			} else {
				float k = (ph - 0.75) / 0.25;
				for (int s = -1; s <= 1; s += 2) {
					vec2 c = vec2(x0 + float(s) * (2.0 + k * 5.0), floor_y - sin(k * 3.1416) * 4.0);
					if (length(w - c) < 1.3) { col = W2; a = 1.0 - k * 0.5; }
				}
				if (abs(w.y - floor_y - 1.0) < 1.0 && abs(w.x - x0) < 2.0 + k * 4.0 && k < 0.6) { col = W1; a = 0.7; }
			}
		}
	} else if (mode < 1.5) {
		// Faíscas: a cada 1/15 s sorteia 3 raios curtos (3 trechos) em volta do corpo; cada um apaga
		// 25% do tempo para piscar. Pontos soltos de faísca nas pontas.
		float fr = floor(t * 15.0 + seed);
		for (int b = 0; b < 3; b++) {
			if (h3(fr, float(b), seed) < 0.25) continue;
			float ang = h3(fr, float(b), 4.0) * 6.2832;
			vec2 c = vec2(cos(ang) * size_px.x * 0.28, sin(ang) * size_px.y * 0.3);
			vec2 p0 = c;
			float dmin = 1e9;
			for (int k = 0; k < 3; k++) {
				vec2 step_ = vec2(h3(fr, float(b * 3 + k), 5.0) - 0.5, h3(fr, float(b * 3 + k), 6.0) - 0.5) * 13.0;
				vec2 p1 = p0 + step_;
				dmin = min(dmin, seg(w, p0, p1));
				p0 = p1;
			}
			if (dmin < 1.2) { col = h3(fr, float(b), 7.0) > 0.5 ? E3 : E2; a = 1.0; }
			else if (dmin < 2.6 && a < 0.5) { col = E0; a = 1.0; }
			if (length(w - p0) < 1.4) { col = E1; a = 1.0; }
		}
	} else {
		// Semente: oval marrom com brilho, cravada no alto do corpo, com duas folhinhas que balançam;
		// um cipó dá meia volta na barriga (elipse) e um pulso verde-claro corre por ele.
		vec2 sc = vec2(3.0, -size_px.y * 0.22);
		vec2 sd = (w - sc) * vec2(1.0, 0.8);
		float sl = length(sd);
		float sway = sin(t * 5.0 + seed) * 1.5;
		vec2 l1 = sc + vec2(-3.0 + sway, -5.0);
		vec2 l2 = sc + vec2(3.0 + sway, -6.0);
		if (length((w - l1) * vec2(0.7, 1.3)) < 2.2 || length((w - l2) * vec2(0.7, 1.3)) < 2.2) { col = G1; a = 1.0; }
		if (seg(w, sc + vec2(0.0, -3.0), sc + vec2(sway * 0.5, -5.0)) < 0.9) { col = G0; a = 1.0; }
		if (sl < 3.5) { col = sl > 2.6 ? S0 : (sd.y < -0.8 && sd.x < 0.5 ? S2 : S1); a = 1.0; }
		// Cipó: elipse em volta da barriga, só a metade da frente (y > centro) e um laço atrás.
		vec2 vc = vec2(0.0, size_px.y * 0.12);
		vec2 vd = (w - vc) / vec2(size_px.x * 0.36, size_px.y * 0.14);
		float vr = length(vd);
		float va = atan(vd.y, vd.x);
		float front = vd.y > -0.2 ? 1.0 : 0.0;
		if (abs(vr - 1.0) < 0.16 && front > 0.5) {
			float pulse = fract(va * 0.16 - t * 1.2);
			col = pulse < 0.1 ? G2 : G1;
			if (abs(vr - 1.0) > 0.11) col = G0;
			a = 1.0;
		}
	}
	if (a <= 0.0) discard;
	float fade = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.9, 1.0, u));
	if (mode > 0.5) fade = 1.0; // faíscas e semente renovam a cada 12 tiques: sem piscar na troca
	COLOR = vec4(col, a * fade);
}
