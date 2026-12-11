shader_type canvas_item;
render_mode blend_mix, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Efeitos Normais em lote (FireFx, camada normal; plano golpes-eletrico-normal, T3). Porte de
// js/entities/vfx-normal.js e do corte/brilho genéricos de js/entities/fx.js e vfx.js: blocos de
// PX = 2 px em 5 tons. Cada fragmento avalia a forma no centro da sua célula.
// INSTANCE_CUSTOM: x = progresso 0..1, y = seed, z = parâmetro, w = modo (0–3 e 8 saíram no T3b):
//   4 casco do Giro Rápido (z = brilho da volta extra) · 5 carga do Hiper-raio · 6 seta da fileira escolhida
//   · 7 feixe do Hiper-raio (z = meia largura) · 9 traço do Ataque
//   Rápido · 10 corte genérico (z = arco) · 11 veia da Revancha (z = acúmulos)
//   Animação própria (T3b, pedido do dono: não copiar o desenho do web):
//   12 rachadura no chão (Pancada; z = 1 com Revancha vermelha) · 13 trilha queimada do Hiper-raio
//   (esfria de laranja a preto; quad ao longo do feixe, z = meia largura) · 14 anel sonoro da Hipervoz
//   (anéis que abrem e tremem) · 15 onda de choque no chão (Derribo e Pancada)
// Margens que o GDScript usa para o tamanho do quad (area_system.gd, NORMAL_*_PAD).

const float PX = 2.0;
const float SHELL_PAD = 8.0;
const float SLASH_PAD = 6.0;

const vec3 N0 = vec3(0.243, 0.220, 0.204); // normal
const vec3 N1 = vec3(0.478, 0.439, 0.408);
const vec3 N2 = vec3(0.769, 0.737, 0.690);
const vec3 N3 = vec3(0.925, 0.902, 0.863);
const vec3 N4 = vec3(1.0, 1.0, 1.0);
const vec3 S0 = vec3(0.173, 0.290, 0.471); // speed
const vec3 S1 = vec3(0.416, 0.604, 0.878);
const vec3 S2 = vec3(0.706, 0.831, 1.0);
const vec3 S3 = vec3(0.902, 0.949, 1.0);
const vec3 H0 = vec3(0.478, 0.082, 0.0);   // hyperbeam
const vec3 H1 = vec3(0.910, 0.349, 0.047);
const vec3 H2 = vec3(1.0, 0.627, 0.188);
const vec3 H3 = vec3(1.0, 0.941, 0.627);
const vec3 R0 = vec3(0.227, 0.078, 0.063); // poeira vermelha (REDDUST)
const vec3 R1 = vec3(0.541, 0.227, 0.165);
const vec3 R2 = vec3(0.769, 0.439, 0.353);
const vec3 R3 = vec3(0.925, 0.690, 0.612);
const vec3 R4 = vec3(1.0, 0.894, 0.847);
const vec3 A0 = vec3(0.290, 0.039, 0.039); // anger
const vec3 A2 = vec3(0.910, 0.188, 0.188);
const vec3 A3 = vec3(1.0, 0.478, 0.416);
const vec3 A4 = vec3(1.0, 0.894, 0.871);
const vec3 V1 = vec3(0.541, 0.478, 0.659); // voice
const vec3 V2 = vec3(0.788, 0.741, 0.910);
const vec3 V3 = vec3(0.953, 0.933, 1.0);

varying vec4 fx;
varying vec2 size_px;
varying vec2 axis;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
	axis = normalize(MODEL_MATRIX[0].xy);
}

float hash3(float a, float b, float c) {
	return fract(sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453);
}

float ease_out(float u) {
	float c = clamp(u, 0.0, 1.0);
	return 1.0 - pow(1.0 - c, 3.0);
}

// Tom r (0..4) de uma paleta: 0 normal · 1 speed · 2 hyperbeam · 3 poeira vermelha · 4 anger.
vec3 pal(int p, int r) {
	if (p == 1) return r == 0 ? S0 : (r == 1 ? S1 : (r == 2 ? S2 : (r == 3 ? S3 : N4)));
	if (p == 2) return r == 0 ? H0 : (r == 1 ? H1 : (r == 2 ? H2 : (r == 3 ? H3 : N4)));
	if (p == 3) return r == 0 ? R0 : (r == 1 ? R1 : (r == 2 ? R2 : (r == 3 ? R3 : R4)));
	if (p == 4) return r == 0 ? A0 : (r <= 2 ? A2 : (r == 3 ? A3 : A4));
	if (p == 5) return r <= 1 ? V1 : (r == 2 ? V2 : (r == 3 ? V3 : N4));
	return r == 0 ? N0 : (r == 1 ? N1 : (r == 2 ? N2 : (r == 3 ? N3 : N4)));
}

// blk do web: bloco de s × s células com o canto em round(pos / PX).
bool blk(vec2 cell, vec2 pos, float s) {
	vec2 b = floor(pos / PX + 0.5);
	return cell.x >= b.x && cell.y >= b.y && cell.x < b.x + s && cell.y < b.y + s;
}

// Abertura do raio na boca (plano colisao-e-origem-dos-golpes, T2): nasce fino (12% da largura) e
// abre em ~30 px numa curva suave, como um jato que sai de um bico e se espalha.
float flare(float x) {
	return 0.12 + 0.88 * smoothstep(0.0, 30.0, x);
}

void fragment() {
	float u = fx.x;
	float seed = fx.y * 997.0;
	float par = fx.z;
	float mode = fx.w;
	float ang = atan(axis.y, axis.x);
	// q = local (girado com o quad); w = mesmo ponto em eixos do mundo.
	vec2 q = (UV - 0.5) * size_px;
	vec2 w = vec2(q.x * axis.x - q.y * axis.y, q.x * axis.y + q.y * axis.x);
	vec2 wcell = floor(w / PX);
	vec2 wc = (wcell + 0.5) * PX;
	vec2 qcell = floor(q / PX);
	vec2 qc = (qcell + 0.5) * PX;
	int r = -1;
	int p = 0;
	float alpha = 1.0;

	if (mode > 3.5 && mode < 4.5) {
		// shellSpin: anel achatado e 3 braços girando a 11 rad/s, com poeira subindo.
		float R = size_px.x * 0.5 - SHELL_PAD;
		float spin = TIME * 11.0 + seed;
		vec2 e = vec2(wc.x, wc.y / 0.42);
		if (abs(length(e) - R * 1.04) < PX * 1.2) { r = 2; alpha = 0.35; }
		float phi = atan(e.y, e.x);
		for (int arm = 0; arm < 3; arm++) {
			float a0 = spin + float(arm) * TAU / 3.0;
			float j0 = floor(mod(a0 - phi, TAU) / 0.1);
			for (int dj = -1; dj <= 1; dj++) {
				float j = j0 + float(dj);
				if (j < 0.0 || j > 13.0) continue;
				float a = a0 - j * 0.1;
				float al = 1.0 - j * 0.06;
				if (blk(wcell, vec2(cos(a) * R, sin(a) * R * 0.42), j < 5.0 ? 2.0 : 1.0)) {
					r = j < 3.0 ? 4 : (j < 8.0 ? 3 : 2);
					alpha = al;
				} else if (r < 0 && blk(wcell, vec2(cos(a) * R * 0.74, sin(a) * R * 0.31), j < 3.0 ? 2.0 : 1.0)) {
					r = 3;
					alpha = al * 0.7;
				}
			}
		}
		float fr = floor(TIME * 14.0);
		for (int i = 0; i < 5; i++) {
			float a = hash3(float(i), fr, seed) * TAU;
			float rr = R * (0.7 + 0.5 * hash3(float(i), 3.0, seed));
			if (blk(wcell, vec2(cos(a) * rr, 8.0 + sin(a) * rr * 0.3 - mod(TIME * 40.0 + float(i) * 5.0, 8.0)), 1.0)) {
				r = 3;
				alpha = 0.7;
			}
		}
		// Volta extra do Giro Rápido evoluído (z = brilho que decai): os braços e o anel acendem um tom.
		if (par > 0.0 && r >= 2) {
			r = min(r + 1, 4);
			alpha = min(1.0, alpha + par * 0.4);
		}
		alpha *= u > 0.85 ? (1.0 - u) / 0.15 : 1.0;
	} else if (mode < 5.5) {
		// hyperCharge: 12 partículas sugadas para a boca e o orbe que cresce.
		p = 2;
		for (int i = 0; i < 12; i++) {
			float pp = fract(u * 3.0 + float(i) / 12.0 + hash3(float(i), 4.0, seed) * 0.3);
			float a = hash3(float(i), 1.0, seed) * TAU;
			float d = 44.0 * (1.0 - pp);
			if (blk(wcell, vec2(cos(a) * d, sin(a) * d * 0.8), pp > 0.7 ? 2.0 : 1.0)) {
				r = pp > 0.6 ? 4 : 3;
				alpha = pp;
			}
		}
		float rad = 3.0 + 11.0 * ease_out(u);
		float dd = length(wc);
		if (dd <= rad * 0.3) { r = 4; alpha = 1.0; }
		else if (dd <= rad * 0.6) { r = 3; alpha = 1.0; }
		else if (dd <= rad) { r = 2; alpha = 0.9; }
		else if (dd <= rad + 2.0 && r < 0) { r = 1; alpha = 0.7; }
	} else if (mode < 6.5) {
		// Seta da fileira (últimos 0,22 s da carga), piscando a 22 Hz.
		p = 2;
		if (mod(floor(TIME * 22.0), 2.0) < 0.5) {
			for (int k = 0; k < 7; k++) {
				if (blk(qcell, vec2(36.0 + float(k) * PX * 2.0, 0.0), 1.0)) r = 4;
			}
			for (int s = -1; s <= 1; s += 2) {
				for (int k = 1; k <= 4; k++) {
					if (blk(qcell, vec2(62.0 - float(k) * 3.0, float(s * k) * 3.0), 1.0)) r = 3;
				}
			}
		}
	} else if (mode < 7.5) {
		// paintBeam: faixa laranja com núcleo branco, nasce fino na boca e abre (flare), ponta afinando,
		// pulso e faíscas.
		p = 2;
		float len = size_px.x;
		float x = qc.x + len * 0.5;
		float k = 1.0 - u;
		float seg = floor(x / (PX * 2.0)) * PX * 2.0;
		float t = seg / len;
		float mouth = flare(seg);
		float tip = t > 0.92 ? 1.0 - (t - 0.92) / 0.08 * 0.5 : 1.0;
		float pulse = 0.88 + 0.12 * sin(seg * 0.08 - TIME * 40.0 + seed);
		float h = max(PX, par * mouth * tip * pulse * (0.72 + 0.28 * k));
		float edge = (hash3(floor(seg / PX), 2.0, seed) - 0.5) * PX;
		float y = qc.y;
		float rr = abs(y) / h;
		if (rr > 0.7) rr = abs(y - edge) / h;
		if (rr <= 1.0 + 0.5 / h) {
			r = rr > 0.9 ? 0 : (rr > 0.66 ? 1 : (rr > 0.4 ? 2 : (rr > 0.18 ? 3 : 4)));
		}
		for (int i = 0; i < 5; i++) {
			float d = mod(TIME * 520.0 + float(i) * len / 5.0, len) - len * 0.5;
			float yy = (hash3(float(i), floor(TIME * 20.0), seed) - 0.5) * par * 1.3;
			if (blk(qcell, vec2(d, yy), 1.0) || blk(qcell, vec2(d + PX, yy), 1.0) || blk(qcell, vec2(d + PX * 2.0, yy), 1.0)) r = 4;
		}
		alpha = k > 0.66 ? 1.0 : (k > 0.33 ? 0.66 : 0.33);
	} else if (mode < 9.5) {
		// qstreak (17 × 3 px de arte, paleta speed), girado na mira.
		p = 1;
		vec2 a = floor(q / PX + vec2(8.5, 1.5));
		if (a.y == 1.0 && a.x >= 0.0 && a.x < 17.0) r = a.x < 5.0 ? 2 : (a.x < 11.0 ? 3 : 4);
		if ((a.y == 0.0 || a.y == 2.0) && a.x >= 9.0 && a.x < 15.0) r = 2;
		alpha = 1.0 - u;
	} else if (mode < 10.5) {
		// drawSlash (fx.js): arco que abre, mais grosso no meio, paleta speed.
		p = 1;
		float k = 1.0 - u;
		float R = (size_px.x * 0.5 - SLASH_PAD) * (0.72 + 0.28 * u);
		float half_a = min(par, TAU) * 0.5;
		float a = atan(qc.y, qc.x);
		if (abs(a) <= half_a) {
			float t = (a + half_a) / (half_a * 2.0);
			float thick = floor(sin(PI * t) * 3.0 * k + 0.5);
			float j = floor((R - length(qc)) / PX + 0.5);
			if (j >= -1.0 && j <= thick) r = j < 0.0 ? 1 : (j == thick ? 4 : (j > thick * 0.5 ? 3 : 2));
		}
		alpha = k > 0.66 ? 1.0 : (k > 0.33 ? 0.66 : 0.33);
	} else if (mode > 11.5 && mode < 12.5) {
		// Rachadura: 6 trincas quebradas saem do centro (rápido, 15% da vida), ficam e somem no fim.
		// O chão é achatado (y × 0,5); borda clara de um lado, como luz rasante.
		float R = size_px.x * 0.5 - 4.0;
		float grow = clamp(u / 0.15, 0.0, 1.0);
		vec2 g = vec2(wc.x, wc.y * 2.0);
		float best = 1e9;
		float lit_side = 0.0;
		for (int c = 0; c < 6; c++) {
			float base = float(c) * TAU / 6.0 + hash3(float(c), 1.0, seed) * 0.8;
			vec2 pt = vec2(0.0);
			float reach = R * (0.55 + 0.45 * hash3(float(c), 2.0, seed)) * grow;
			for (int k = 0; k < 6; k++) {
				float a = base + (hash3(float(c), float(k), seed) - 0.5) * 0.9;
				vec2 nx = pt + vec2(cos(a), sin(a)) * reach / 6.0;
				vec2 ab = nx - pt;
				float t = clamp(dot(g - pt, ab) / max(dot(ab, ab), 0.001), 0.0, 1.0);
				float d = length(g - (pt + ab * t)) / (1.0 - 0.6 * float(k) / 6.0);
				if (d < best) {
					best = d;
					lit_side = ab.x * (g.y - pt.y) - ab.y * (g.x - pt.x);
				}
				pt = nx;
			}
		}
		p = par > 0.5 ? 3 : 0;
		if (best < 1.6) r = 0;
		else if (best < 3.2 && lit_side > 0.0) r = 3;
		else if (best < 3.2) r = 1;
		alpha = u < 0.6 ? 1.0 : (u < 0.8 ? 0.66 : 0.33);
	} else if (mode > 12.5 && mode < 13.5) {
		// Trilha queimada: brasa laranja no meio que esfria, bordas carbonizadas irregulares.
		float len = size_px.x;
		float x = qc.x + len * 0.5;
		float edge = par * (0.75 + 0.35 * hash3(floor(x / 6.0), 3.0, seed));
		float d = abs(qc.y);
		float ends = smoothstep(0.0, 18.0, x) * smoothstep(0.0, 18.0, len - x);
		if (d < edge * ends) {
			float core = 1.0 - d / max(edge, 0.001);
			float heat = core * (1.0 - smoothstep(0.0, 0.6, u)) + 0.25 * hash3(floor(x / PX), floor(TIME * 8.0), seed) * (1.0 - u);
			if (heat > 0.55) { p = 2; r = 3; }
			else if (heat > 0.3) { p = 2; r = 2; }
			else if (heat > 0.12) { p = 2; r = 1; }
			else { p = 0; r = 0; }
			alpha = u < 0.7 ? 0.85 : 0.85 * (1.0 - (u - 0.7) / 0.3);
			if (r == 0 && hash3(floor(qc.x / PX), floor(qc.y / PX), 9.0) < u) r = -1;
		}
	} else if (mode > 13.5 && mode < 14.5) {
		// Anel sonoro: 3 anéis que abrem com atraso e tremem em ondas.
		p = 5;
		float R = size_px.x * 0.5 - 6.0;
		float rr = length(wc);
		float an = atan(wc.y, wc.x);
		for (int k = 0; k < 3; k++) {
			float uk = clamp((u - float(k) * 0.12) / 0.7, 0.0, 1.0);
			if (uk <= 0.0 || uk >= 1.0) continue;
			float rad = R * (0.2 + 0.8 * ease_out(uk));
			float wob = sin(an * 9.0 + TIME * 30.0 + float(k) * 2.0) * 2.0 * (1.0 - uk);
			float d = abs(rr - rad - wob);
			float th = 2.5 - float(k) * 0.5;
			if (d < th) {
				r = max(r, k == 0 ? 3 : 2);
				alpha = uk < 0.5 ? 0.66 : 0.33;
			}
		}
	} else if (mode > 14.5) {
		// Onda de choque no chão: anel achatado de poeira que abre e se quebra.
		float R = size_px.x * 0.5 - 4.0;
		vec2 g = vec2(wc.x, wc.y / 0.42);
		float rr = length(g);
		float rad = R * (0.15 + 0.85 * ease_out(u * 1.2));
		float d = abs(rr - rad);
		float broken = step(u * 0.9, hash3(floor(atan(g.y, g.x) * 10.0), floor(u * 8.0), seed));
		if (d < 3.0 * (1.0 - u) + 1.0 && broken > 0.5) {
			r = d < 1.5 ? 3 : 2;
			alpha = u < 0.5 ? 0.9 : 0.9 * (1.0 - (u - 0.5) / 0.5);
		}
	} else {
		// Veia de raiva (sprite 'anger', 11 × 11): pisca e pulsa mais rápido com mais Revancha.
		p = 4;
		float n = par;
		float f = mod(floor(TIME * (3.0 + n * 1.3)), 2.0);
		float sc = (0.85 + n * 0.11) * (1.0 + 0.1 * sin(TIME * (6.0 + n * 2.0)));
		vec2 a = floor(w / (PX * sc) + 5.5);
		for (int sx = -1; sx <= 1; sx += 2) {
			for (int sy = -1; sy <= 1; sy += 2) {
				vec2 c = vec2(5.0 + float(sx) * (2.0 + f), 5.0 + float(sy) * (2.0 + f));
				if (all(equal(a, c))) r = 4;
				for (int i = 1; i <= 2; i++) {
					if (all(equal(a, c + vec2(float(sx * i), 0.0))) || all(equal(a, c + vec2(0.0, float(sy * i))))) r = max(r, i == 1 ? 3 : 2);
				}
			}
		}
		if (r < 0) {
			// Contorno: vizinho de uma célula pintada.
			for (int sx = -1; sx <= 1; sx += 2) {
				for (int sy = -1; sy <= 1; sy += 2) {
					vec2 c = vec2(5.0 + float(sx) * (2.0 + f), 5.0 + float(sy) * (2.0 + f));
					for (int i = 0; i <= 2; i++) {
						vec2 h1 = c + vec2(float(sx * i), 0.0);
						vec2 h2 = c + vec2(0.0, float(sy * i));
						vec2 d1 = abs(a - h1);
						vec2 d2 = abs(a - h2);
						if (d1.x + d1.y == 1.0 || d2.x + d2.y == 1.0) r = 0;
					}
				}
			}
		}
	}
	if (r < 0 || alpha <= 0.01) discard;
	COLOR = vec4(pal(p, r), clamp(alpha, 0.0, 1.0));
	COLOR.a *= attack_alpha;
}
