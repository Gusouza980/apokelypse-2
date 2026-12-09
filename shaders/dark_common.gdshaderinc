// Peças comuns dos golpes de Sombrio (plano 2026-12-07-golpes-sombrio, T6): paleta, fumaça, olhos, presas e composição.
// Desenho liso do Godot (sem células de 2 px): sombra preto-azulada que cobre (tinta), brilho roxo-noite e magenta-escuro somado nas
// bordas, olhos que acendem no escuro; o Medo em lilás pálido e gotas de suor. Usado por fx_dark_type.gdshader e shot_blob.gdshader.
// Composição em alfa pré-multiplicado: `dk_over` pinta por cima, `dk_glow` soma luz sem cobrir (com blend_premul_alpha vira brilho
// aditivo; no shot_blob, que é blend_mix, vira cor clara).

const float DK_TAU = 6.2831853;
const vec3 DK_INK = vec3(0.035, 0.02, 0.07);     // preto azulado: corpo da sombra
const vec3 DK_NIGHT = vec3(0.12, 0.06, 0.21);    // roxo-noite
const vec3 DK_SHADE = vec3(0.24, 0.11, 0.38);    // violeta escuro
const vec3 DK_PURPLE = vec3(0.46, 0.19, 0.70);   // violeta
const vec3 DK_MAGENTA = vec3(0.72, 0.12, 0.52);  // magenta-escuro
const vec3 DK_GLOW = vec3(0.80, 0.30, 1.0);      // brilho violeta-magenta
const vec3 DK_HOT = vec3(1.0, 0.62, 0.95);       // fio claro do corte
const vec3 DK_EYE = vec3(1.0, 0.16, 0.34);       // olho que brilha (vermelho-magenta)
const vec3 DK_EYE_CORE = vec3(1.0, 0.86, 0.72);  // miolo do olho
const vec3 DK_FANG = vec3(0.86, 0.82, 0.95);     // presa (osso lilás)
const vec3 DK_LILAC = vec3(0.76, 0.68, 1.0);     // Medo: lilás pálido
const vec3 DK_PALE = vec3(0.90, 0.93, 1.0);      // gota de suor
const vec3 DK_SHIELD = vec3(0.45, 0.90, 1.0);    // escudo arrancado (o mesmo ciano da aura da horda)
const vec3 DK_GOLD = vec3(1.0, 0.84, 0.36);      // gema roubada
const vec3 DK_BLADE = vec3(0.56, 0.54, 0.68);    // aço escuro das garras (Afiar Garras)
const vec3 DK_BLOOD = vec3(0.86, 0.10, 0.24);    // Retaliação: rubro-magenta

float dk_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float dk_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 s = f * f * (3.0 - 2.0 * f);
	float a = dk_hash(i);
	float b = dk_hash(i + vec2(1.0, 0.0));
	float c = dk_hash(i + vec2(0.0, 1.0));
	float d = dk_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, s.x), mix(c, d, s.x), s.y);
}

// Fumaça: ruído em 3 oitavas (0..1).
float dk_fbm(vec2 p) {
	float v = dk_noise(p) * 0.55;
	v += dk_noise(p * 2.03 + vec2(5.2, 1.3)) * 0.3;
	v += dk_noise(p * 4.1 + vec2(1.7, 9.2)) * 0.15;
	return v;
}

vec2 dk_rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

float dk_ease(float x) {
	x = clamp(x, 0.0, 1.0);
	return 1.0 - (1.0 - x) * (1.0 - x);
}

// Cobertura 0..1 de uma distância com sinal `d` (px; < 0 dentro), borda suave de `w` px.
float dk_fill(float d, float w) {
	return clamp(0.5 - d / max(w, 0.001), 0.0, 1.0);
}

float dk_seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
	return length(pa - ba * h);
}

// Triângulo de ponta em +x (presa, espinho): base em x = 0 com meia largura `w`, ponta em x = L.
float dk_spike(vec2 p, float L, float w) {
	float t = clamp(p.x / max(L, 0.001), 0.0, 1.0);
	float half_w = w * (1.0 - t);
	return max(max(abs(p.y) - half_w, -p.x), p.x - L);
}

// Brilho de quatro pontas de raio `R` px: 0..1.
float dk_glint(vec2 p, float R) {
	vec2 a = abs(p) / max(R, 0.001);
	float arms = max(max(0.0, 1.0 - (a.x * 8.0 + a.y)), max(0.0, 1.0 - (a.y * 8.0 + a.x)));
	float core = max(0.0, 1.0 - length(a) * 3.5);
	return clamp(arms * arms * 1.5 + core * core * 1.5, 0.0, 1.0);
}

void dk_over(inout vec4 acc, vec3 col, float a) {
	a = clamp(a, 0.0, 1.0);
	acc = acc * (1.0 - a) + vec4(col * a, a);
}

void dk_glow(inout vec4 acc, vec3 col, float k) {
	acc.rgb += col * max(k, 0.0);
}

// Um olho que brilha no escuro: amêndoa inclinada (o canto de fora sobe), halo e miolo claro. `p` centrado no olho, `side` −1 esquerdo
// e 1 direito, `s` = escala (1 = olho de ~7 px), `open` 0..1 (pálpebra), `a` = força.
void dk_eye(inout vec4 acc, vec2 p, float s, float side, float open, float a) {
	vec2 e = dk_rot(p / max(s, 0.001), 0.38 * side);
	float t = clamp(e.x / 3.4, -1.0, 1.0);
	float h = 1.5 * clamp(open, 0.0, 1.0) * (1.0 - t * t) + 0.05;
	float d = max(abs(e.y) - h, abs(e.x) - 3.4);
	dk_glow(acc, DK_EYE, exp(-dot(e, e) / 9.0) * 0.55 * a * (0.4 + 0.6 * open));
	dk_over(acc, DK_EYE, dk_fill(d * s, 0.9) * a);
	dk_glow(acc, DK_EYE, dk_fill(d * s, 0.9) * a * 0.5);
	dk_glow(acc, DK_EYE_CORE, dk_fill((abs(e.x) * 0.7 + abs(e.y) * 1.4 - 0.9) * s, 0.8) * a * open);
}

// Par de olhos separados por `gap` px.
void dk_eyes(inout vec4 acc, vec2 p, float s, float gap, float open, float a) {
	dk_eye(acc, p + vec2(gap * 0.5, 0.0), s, -1.0, open, a);
	dk_eye(acc, p - vec2(gap * 0.5, 0.0), s, 1.0, open, a);
}

// Uma mandíbula de sombra deitada em +x a partir da dobradiça: corpo de fumaça preto-azulada com borda magenta e presas no lado de
// dentro (y = 0). `side` −1 = de cima (corpo em y < 0), 1 = de baixo. `L` = comprimento, `fade` 0..1 (some em fumaça), `seed`,
// `clock` = relógio da fumaça (TIME).
void dk_jaw(inout vec4 acc, vec2 p, float L, float side, float fade, float seed, float clock) {
	float yy = -side * p.y; // > 0 = lado do corpo
	float x = p.x / max(L, 0.001);
	float smoke = dk_fbm(p * 0.12 + vec2(seed * 13.0, clock * 1.5));
	float thick = L * 0.42 * sqrt(clamp(x, 0.0, 1.0)) * clamp(1.15 - x, 0.0, 1.0) * (0.75 + 0.5 * smoke);
	float d_body = max(max(yy - thick, -yy - 0.5), max(-p.x, p.x - L));
	// Presas: dentes em serra no lado de dentro, maiores no meio; os caninos (perto da ponta) mais longos.
	float tw = L * 0.13;
	float tt = fract(p.x / tw);
	float tri = 1.0 - abs(tt - 0.5) * 2.0;
	float canine = exp(-pow((x - 0.78) * 9.0, 2.0)) * 1.8;
	float th = L * (0.07 + 0.06 * canine) * tri * step(0.22, x) * step(x, 0.92);
	float d_tooth = max(-yy - th, yy - 0.5);
	float dissolve = smoothstep(fade, fade + 0.25, 1.0 - smoke * 0.9);
	float a = dissolve;
	dk_glow(acc, DK_MAGENTA, exp(-max(d_body, 0.0) * max(d_body, 0.0) / 14.0) * step(0.0, p.x) * step(p.x, L) * 0.55 * a);
	dk_over(acc, DK_INK, dk_fill(d_body, 1.2) * 0.95 * a);
	dk_glow(acc, DK_PURPLE, dk_fill(d_body + 2.0, 1.2) * (1.0 - dk_fill(d_body + 4.5, 1.5)) * 0.5 * a);
	dk_over(acc, mix(DK_FANG, DK_LILAC, clamp(-yy / max(th, 0.001), 0.0, 1.0) * 0.6), dk_fill(d_tooth, 0.8) * step(0.0, th - 0.4) * a);
}
