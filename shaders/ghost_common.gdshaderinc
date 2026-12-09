// Peças comuns dos golpes de Fantasma (plano 2026-12-07-golpes-fantasma, T6): paleta, chama fria, rosto espectral, corrente etérea e
// fiapos de ectoplasma. Desenho liso do Godot: translúcido (o corpo cobre pouco e o brilho soma), azul-fantasma, verde-espectral e roxo
// pálido. Usa as ferramentas de dark_common.gdshaderinc (ruído, rotação, cobertura, dk_over/dk_glow), que precisa vir incluído antes.
// Usado por fx_ghost_type.gdshader e shot_blob.gdshader.

const vec3 GH_DEEP = vec3(0.05, 0.06, 0.18);     // azul-noite: o miolo translúcido
const vec3 GH_DUSK = vec3(0.16, 0.14, 0.40);     // índigo
const vec3 GH_BLUE = vec3(0.32, 0.52, 1.0);      // azul-fantasma
const vec3 GH_CYAN = vec3(0.58, 0.90, 1.0);      // ciano pálido
const vec3 GH_GREEN = vec3(0.30, 1.0, 0.68);     // verde-espectral
const vec3 GH_MINT = vec3(0.72, 1.0, 0.86);      // miolo verde quase branco
const vec3 GH_LAV = vec3(0.74, 0.62, 1.0);       // roxo pálido
const vec3 GH_VIOLET = vec3(0.48, 0.30, 0.90);   // violeta
const vec3 GH_WHITE = vec3(0.92, 0.96, 1.0);     // fio claro
const vec3 GH_TONGUE = vec3(0.86, 0.40, 0.72);   // língua (rosa-lilás)
const vec3 GH_TONGUE_HI = vec3(1.0, 0.78, 0.94); // brilho molhado da língua
const vec3 GH_BONE = vec3(0.84, 0.88, 0.98);     // osso espectral

// Chama fria: gota com a ponta para cima (y < 0), base redonda de meia largura `w` e altura `h`; `wob` entorta a ponta.
float gh_flame_d(vec2 p, float w, float h, float wob) {
	float t = clamp(-p.y / max(h, 0.001), 0.0, 1.0);
	vec2 q = vec2(p.x + wob * t * t, p.y);
	if (q.y > 0.0) {
		return length(q) - w;
	}
	return max(abs(q.x) - w * pow(1.0 - t, 1.25), -q.y - h);
}

// Uma chama fria em `p` (base no centro): halo, corpo translúcido na cor `col` e miolo `core`; `a` = força, `clock` = TIME, `seed`.
void gh_flame(inout vec4 acc, vec2 p, float w, float h, vec3 col, vec3 core, float a, float clock, float seed) {
	float wob = (dk_noise(vec2(seed * 11.0, clock * 5.0)) - 0.5) * w * 2.2;
	float fl = 0.85 + 0.15 * sin(clock * 17.0 + seed * 40.0);
	float hh = h * fl;
	float d = gh_flame_d(p, w, hh, wob);
	dk_glow(acc, col, exp(-max(d, 0.0) * max(d, 0.0) / max(w * w * 0.9, 0.5)) * 0.55 * a);
	dk_over(acc, col * 0.55, dk_fill(d, 1.0) * 0.45 * a);
	dk_glow(acc, col, dk_fill(d, 1.0) * 0.55 * a);
	float dc = gh_flame_d(p - vec2(0.0, -w * 0.15), w * 0.5, hh * 0.55, wob * 0.6);
	dk_glow(acc, core, dk_fill(dc, 1.0) * 0.9 * a);
}

// Rosto espectral (cabeça de lençol que se desfaz embaixo): `p` centrado na cabeça, `s` = escala (1 ≈ 12 px de largura), `wail` 0..1
// abre a boca, `col` = cor do corpo, `a` = força. Corpo translúcido, olhos e boca escuros com brilho no fundo do olho.
void gh_face(inout vec4 acc, vec2 p, float s, float wail, vec3 col, float a, float clock, float seed) {
	vec2 f = p / max(s, 0.001);
	float tail = clamp(f.y / 9.0, 0.0, 1.0);
	float wave = sin(f.y * 0.9 - clock * 8.0 + seed * 9.0) * 1.6 * tail;
	vec2 g = vec2(f.x + wave, f.y);
	float head = length(g * vec2(1.0, 0.92) - vec2(0.0, -1.0)) - 6.0;
	float body = max(abs(g.x) - 6.0 * (1.0 - tail * 0.75), max(-g.y, g.y - 12.0));
	float d = min(head, body) * s;
	float fade_tail = 1.0 - smoothstep(4.0, 12.0, f.y);
	dk_glow(acc, col, exp(-max(d, 0.0) * max(d, 0.0) / (8.0 * s * s)) * 0.45 * a * fade_tail);
	dk_over(acc, col * 0.6, dk_fill(d, 1.0) * 0.5 * a * fade_tail);
	dk_glow(acc, col, dk_fill(d, 1.0) * 0.45 * a * fade_tail);
	dk_glow(acc, GH_WHITE, dk_fill(abs(d + 1.2 * s) - 0.6 * s, 1.0) * 0.35 * a * fade_tail * step(f.y, 2.0));
	for (int k = 0; k < 2; k++) {
		vec2 e = (f - vec2((float(k) * 2.0 - 1.0) * 2.4, -2.2)) / vec2(1.2, 1.7 + wail * 0.4);
		float de = (length(e) - 1.0) * s * 1.2;
		dk_over(acc, GH_DEEP, dk_fill(de, 0.9) * 0.9 * a);
		dk_glow(acc, GH_CYAN, exp(-dot(e, e) * 6.0) * 0.6 * a);
	}
	vec2 m = (f - vec2(0.0, 1.8 + wail * 0.6)) / vec2(1.3 + wail * 0.5, 0.6 + wail * 2.0);
	dk_over(acc, GH_DEEP, dk_fill((length(m) - 1.0) * s * 1.5, 0.9) * 0.85 * a);
}

// Corrente etérea deitada em +x de 0 a `L`: elos de `link` px alternando o anel (de frente) e a barra (de lado); `th` = espessura,
// `col` = cor, `a` = força. Os elos brilham e são translúcidos.
void gh_chain(inout vec4 acc, vec2 p, float L, float link, float th, vec3 col, float a) {
	if (p.x < -link || p.x > L + link) {
		return;
	}
	float x = clamp(p.x, 0.0, L);
	float idx = floor(x / link);
	float lx = p.x - (idx + 0.5) * link;
	float d;
	if (mod(idx, 2.0) < 0.5) {
		vec2 e = vec2(lx / (link * 0.62), p.y / (link * 0.36));
		d = abs(length(e) - 1.0) * link * 0.34 - th * 0.5;
	} else {
		d = length(vec2(max(abs(lx) - link * 0.5, 0.0), p.y)) - th * 0.55;
	}
	d = max(d, max(-p.x, p.x - L));
	dk_glow(acc, col, exp(-max(d, 0.0) * max(d, 0.0) / (th * th * 1.5 + 0.5)) * 0.5 * a);
	dk_over(acc, GH_DUSK, dk_fill(d, 0.8) * 0.55 * a);
	dk_glow(acc, col, dk_fill(d, 0.8) * 0.8 * a);
	dk_glow(acc, GH_WHITE, dk_fill(d + th * 0.3, 0.7) * 0.5 * a * step(p.y, 0.0));
}

// Fiapos de ectoplasma: brilho em faixas de fumaça que sobem (0..1), para névoas e rastros.
float gh_wisps(vec2 p, float clock, float seed) {
	float n = dk_fbm(vec2(p.x * 0.07 + seed * 5.0, p.y * 0.05 + clock * 0.9));
	float ridge = 1.0 - abs(n * 2.0 - 1.0);
	return pow(ridge, 5.0);
}

// Osso espectral deitado em x, de meio comprimento `h` e meia espessura `t`, com as duas pontas de nó duplo (distância com sinal).
float gh_bone_d(vec2 p, float h, float t) {
	float shaft = length(vec2(max(abs(p.x) - h, 0.0), p.y)) - t;
	vec2 a = vec2(abs(p.x), abs(p.y));
	float knob = length(a - vec2(h, t * 0.9)) - t * 1.25;
	return min(shaft, knob);
}
