// Peças comuns dos golpes de Aço (plano 2026-12-07-golpes-aco, T6): paleta, cromado, engrenagem, faísca, ruído e composição.
// Desenho liso do Godot (sem células de 2 px): bordas suavizadas em ~1 px, metal com reflexo em faixa (cromado) e brilho frio
// somado. Usado por fx_steel_type.gdshader e shot_blob.gdshader. Composição em alfa pré-multiplicado: `st_over` pinta por cima,
// `st_glow` soma luz sem cobrir (com blend_premul_alpha a soma vira brilho aditivo; no shot_blob, que é blend_mix, vira cor clara).
// Paleta: aço azul-acinzentado e prata, brilho frio branco-azulado, faíscas de esmeril em branco-palha (nunca laranja de fogo);
// o Ímã em azul-elétrico e magenta frio.

const float ST_TAU = 6.2831853;
const vec3 ST_INK = vec3(0.10, 0.12, 0.17);      // contorno
const vec3 ST_DARK = vec3(0.22, 0.26, 0.34);     // aço na sombra
const vec3 ST_STEEL = vec3(0.50, 0.57, 0.67);    // aço azul-acinzentado
const vec3 ST_LIGHT = vec3(0.74, 0.80, 0.88);    // aço claro
const vec3 ST_SILVER = vec3(0.88, 0.92, 0.97);   // prata
const vec3 ST_WHITE = vec3(0.97, 0.99, 1.0);     // reflexo
const vec3 ST_COLD = vec3(0.50, 0.74, 1.0);      // brilho frio
const vec3 ST_ICE = vec3(0.78, 0.90, 1.0);       // brilho frio claro
const vec3 ST_SPARK = vec3(1.0, 0.95, 0.78);     // faísca de esmeril (branco-palha)
const vec3 ST_MAG = vec3(0.32, 0.56, 1.0);       // Ímã: azul-elétrico
const vec3 ST_MAG_PINK = vec3(0.86, 0.38, 1.0);  // Ímã: magenta frio
const vec3 ST_DUST = vec3(0.70, 0.70, 0.72);     // poeira cinza

float st_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float st_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 s = f * f * (3.0 - 2.0 * f);
	float a = st_hash(i);
	float b = st_hash(i + vec2(1.0, 0.0));
	float c = st_hash(i + vec2(0.0, 1.0));
	float d = st_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, s.x), mix(c, d, s.x), s.y);
}

vec2 st_rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

float st_ease(float x) {
	x = clamp(x, 0.0, 1.0);
	return 1.0 - (1.0 - x) * (1.0 - x);
}

// Cobertura 0..1 de uma distância com sinal `d` (px; < 0 dentro), borda suave de `w` px.
float st_fill(float d, float w) {
	return clamp(0.5 - d / max(w, 0.001), 0.0, 1.0);
}

// Caixa de meia medida `b` e cantos de raio `r` (distância com sinal).
float st_box(vec2 p, vec2 b, float r) {
	vec2 d = abs(p) - b + r;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

// Distância ao segmento a-b.
float st_seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
	return length(pa - ba * h);
}

// Triângulo de ponta em +x (espinho/lasca): base em x = 0 com meia largura `w`, ponta em x = L. Distância aproximada.
float st_spike(vec2 p, float L, float w) {
	float t = clamp(p.x / max(L, 0.001), 0.0, 1.0);
	float half_w = w * (1.0 - t);
	return max(max(abs(p.y) - half_w, -p.x), p.x - L);
}

// Engrenagem de raio `R` com `n` dentes de altura `h` (distância com sinal; furo no meio de raio `hole`).
float st_gear(vec2 p, float R, float n, float h, float hole) {
	float a = atan(p.y, p.x);
	float l = length(p);
	float tooth = smoothstep(-0.25, 0.25, cos(a * n)) * h;
	float d = l - (R + tooth);
	return max(d, hole - l);
}

// Metal cromado: `t` −1 (alto) .. 1 (baixo) dá o reflexo em faixa (céu frio em cima, horizonte claro, chão escuro).
vec3 st_chrome(float t) {
	vec3 sky = mix(ST_ICE, ST_LIGHT, clamp(t + 1.0, 0.0, 1.0));
	vec3 ground = mix(ST_DARK, ST_STEEL, clamp(t * 1.6, 0.0, 1.0));
	vec3 c = t < 0.0 ? sky : ground;
	c = mix(c, ST_WHITE, exp(-pow(t * 9.0, 2.0)) * 0.9);
	return c;
}

// Faísca de quatro pontas (reflexo no metal) de raio `R` px: 0..1.
float st_glint(vec2 p, float R) {
	vec2 a = abs(p) / max(R, 0.001);
	float arms = max(max(0.0, 1.0 - (a.x * 8.0 + a.y)), max(0.0, 1.0 - (a.y * 8.0 + a.x)));
	float core = max(0.0, 1.0 - length(a) * 3.5);
	return clamp(arms * arms * 1.5 + core * core * 1.5, 0.0, 1.0);
}

// Risco de faísca: segmento curto e brilhante de `a` a `b`, mais forte na ponta `b`.
float st_streak(vec2 p, vec2 a, vec2 b, float w) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
	float d = length(pa - ba * h);
	return clamp(w + 0.5 - d, 0.0, 1.0) * (0.35 + 0.65 * h);
}

// Composição em alfa pré-multiplicado.
void st_over(inout vec4 acc, vec3 col, float a) {
	a = clamp(a, 0.0, 1.0);
	acc = acc * (1.0 - a) + vec4(col * a, a);
}

void st_glow(inout vec4 acc, vec3 col, float k) {
	acc.rgb += col * max(k, 0.0);
}

// Punho de aço com os nós dos dedos em +x; `s` = escala (1 = punho de ~18 px). Pinta em `acc`.
void st_fist(inout vec4 acc, vec2 p, float s, float a) {
	p /= max(s, 0.001);
	float body = st_box(p - vec2(-1.0, 0.0), vec2(7.0, 6.5), 3.0);
	float k = 1e5;
	for (int j = 0; j < 4; j++) {
		float y = (float(j) - 1.5) * 3.3;
		k = min(k, length(p - vec2(6.2, y)) - 2.1);
	}
	float thumb = st_box(p - vec2(1.0, 6.2), vec2(4.5, 1.6), 1.5);
	float cuff = st_box(p - vec2(-10.0, 0.0), vec2(3.0, 7.5), 1.2);
	float d = min(min(body, k), min(thumb, cuff));
	// Aço escovado: claro em cima, escuro embaixo, uma faixa de reflexo e os vãos entre os dedos marcados.
	float sh = clamp(p.y / 8.0, -1.0, 1.0);
	vec3 c = mix(ST_LIGHT, ST_DARK, 0.5 + 0.5 * sh);
	c = mix(c, ST_WHITE, exp(-pow((sh + 0.45) * 5.0, 2.0)) * 0.7);
	float gap = step(3.0, p.x) * (1.0 - smoothstep(0.2, 0.7, abs(fract(p.y / 3.3 + 0.5) - 0.5) * 3.3));
	c = mix(c, ST_DARK * 0.7, gap * 0.8 * step(abs(p.y), 5.0));
	c = mix(c, ST_DARK, step(-8.0, p.x) * step(p.x, -6.5) * 0.6);
	c = mix(c, ST_STEEL * 0.8, step(p.x, -8.0) * (0.5 + 0.5 * sh));
	st_over(acc, ST_INK, st_fill(d * s - 1.3, 1.0) * a);
	st_over(acc, c, st_fill(d * s, 1.0) * a);
	for (int j = 0; j < 4; j++) {
		float y = (float(j) - 1.5) * 3.3;
		st_glow(acc, ST_WHITE, exp(-dot(p - vec2(6.6, y - 0.9), p - vec2(6.6, y - 0.9)) / 0.6) * 0.55 * a);
	}
}

// Bomba Ímã: esfera de aço com cinta e dois polos (azul e magenta) e laços de campo que giram. `t` = relógio.
void st_bomb(inout vec4 acc, vec2 w, float R, float t, float hot) {
	for (int k = 0; k < 3; k++) {
		float fk = float(k);
		vec2 lp = st_rot(w, t * 2.5 + fk * 1.047);
		float e = length(lp * vec2(1.0, 2.6)) - R * (1.55 + 0.12 * fk);
		float dash = 0.55 + 0.45 * sin(atan(lp.y, lp.x) * 3.0 - t * 14.0 + fk);
		st_glow(acc, k == 1 ? ST_MAG_PINK : ST_MAG, exp(-e * e / 1.2) * dash * (0.75 + 0.6 * hot));
	}
	st_glow(acc, ST_MAG, exp(-dot(w, w) / (R * R * 3.5)) * (0.35 + 0.5 * hot));
	float d = length(w) - R;
	vec2 n = w / max(R, 0.001);
	float lit = clamp(0.5 - n.x * 0.35 - n.y * 0.55, 0.0, 1.0);
	vec3 c = mix(ST_DARK, ST_LIGHT, lit);
	float band = st_fill(abs(n.y + n.x * 0.2) * R - R * 0.18, 1.0);
	c = mix(c, ST_STEEL * 0.8, band);
	c = mix(c, ST_MAG, st_fill(length(w - vec2(-R * 0.62, R * 0.1)) - R * 0.3, 1.0));
	c = mix(c, ST_MAG_PINK, st_fill(length(w - vec2(R * 0.62, -R * 0.1)) - R * 0.3, 1.0));
	st_over(acc, ST_INK, st_fill(d - 1.2, 1.0));
	st_over(acc, c, st_fill(d, 1.0));
	st_glow(acc, ST_WHITE, st_glint(w - vec2(-R * 0.35, -R * 0.45), R * 0.9) * (0.8 + 0.4 * hot));
}
