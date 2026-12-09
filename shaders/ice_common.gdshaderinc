// Peças comuns dos golpes de Gelo (plano 2026-12-08-golpes-gelo, T6): paleta, cristal facetado, floco de neve, geada que se ramifica,
// neve em pó e cores de aurora. Desenho liso do Godot: o gelo é translúcido e refrata (corpo claro que cobre pouco, faces com tons
// diferentes, fio branco na aresta e brilho frio somado). Usa as ferramentas de dark_common.gdshaderinc (ruído, rotação, cobertura,
// dk_over/dk_glow), que precisa vir incluído antes. Usado por fx_ice_type.gdshader e shot_blob.gdshader.

const vec3 IC_DEEP = vec3(0.08, 0.22, 0.42);     // azul de geleira profundo (sombra dentro do gelo)
const vec3 IC_BLUE = vec3(0.28, 0.58, 0.94);     // azul-glacial
const vec3 IC_CYAN = vec3(0.52, 0.92, 1.0);      // ciano frio
const vec3 IC_ICE = vec3(0.78, 0.93, 1.0);       // gelo claro
const vec3 IC_WHITE = vec3(0.95, 0.98, 1.0);     // branco-azulado
const vec3 IC_MIST = vec3(0.74, 0.85, 0.95);     // neblina fria
const vec3 IC_SNOW = vec3(0.92, 0.95, 1.0);      // neve
const vec3 IC_SHADE = vec3(0.46, 0.6, 0.78);     // sombra da neve
const vec3 AU_GREEN = vec3(0.30, 1.0, 0.62);     // aurora: verde
const vec3 AU_TEAL = vec3(0.25, 0.88, 0.95);     // aurora: verde-ciano
const vec3 AU_VIOLET = vec3(0.62, 0.40, 1.0);    // aurora: violeta
const vec3 AU_PINK = vec3(0.98, 0.48, 0.86);     // aurora: borda rosada

// Cor da aurora ao longo de `t` (0..1 e repete): verde → ciano → violeta → verde.
vec3 au_col(float t) {
	t = fract(t);
	if (t < 0.34) {
		return mix(AU_GREEN, AU_TEAL, t / 0.34);
	}
	if (t < 0.67) {
		return mix(AU_TEAL, AU_VIOLET, (t - 0.34) / 0.33);
	}
	return mix(AU_VIOLET, AU_GREEN, (t - 0.67) / 0.33);
}

// Cristal deitado em +x, da base (x = 0) à ponta (x = L), meia largura `w`: coluna que afina numa ponta facetada (distância com sinal).
float ic_shard_d(vec2 p, float L, float w) {
	float shoulder = L * 0.62;
	float t = clamp((p.x - shoulder) / max(L - shoulder, 0.001), 0.0, 1.0);
	float half_w = w * (1.0 - t) * (0.85 + 0.15 * clamp(p.x / max(shoulder, 0.001), 0.0, 1.0));
	return max(max(abs(p.y) - half_w, -p.x), p.x - L);
}

// Um cristal de gelo facetado em `p` (eixo local: base em 0, ponta em +x), comprimento `L`, meia largura `w`, força `a`, `shine` move o
// reflexo que corre pelo cristal (0..1). Face de cima clara, de baixo azul, aresta do meio branca, borda ciano e halo frio.
void ic_shard(inout vec4 acc, vec2 p, float L, float w, float a, float shine) {
	if (a <= 0.001 || L <= 0.5) {
		return;
	}
	float d = ic_shard_d(p, L, w);
	if (d > w * 3.0 + 4.0) {
		return;
	}
	float body = dk_fill(d, 0.9);
	dk_glow(acc, IC_CYAN, exp(-max(d, 0.0) * max(d, 0.0) / max(w * w * 1.2, 1.0)) * 0.35 * a);
	vec3 face = p.y < 0.0 ? mix(IC_ICE, IC_WHITE, 0.4) : mix(IC_BLUE, IC_CYAN, 0.35);
	float depth = clamp(p.x / max(L, 0.001), 0.0, 1.0);
	dk_over(acc, mix(face, IC_DEEP, 0.25 * (1.0 - depth)), body * 0.62 * a);
	dk_glow(acc, face, body * 0.25 * a);
	float ridge = dk_fill(abs(p.y) - 0.45, 0.7) * body;
	dk_glow(acc, IC_WHITE, ridge * 0.55 * a);
	float rim = dk_fill(abs(d + 0.6) - 0.5, 0.6);
	dk_glow(acc, IC_CYAN, rim * 0.6 * a);
	float band = exp(-pow((p.x - L * shine) / max(L * 0.12, 1.0), 2.0));
	dk_glow(acc, IC_WHITE, band * body * 0.8 * a);
}

// Floco de neve de seis braços com ramos, raio `R`, em `p`; devolve a intensidade 0..1 (para somar como brilho).
float ic_flake(vec2 p, float R) {
	float an = atan(p.y, p.x);
	float r = length(p);
	float sect = 1.0471976;
	float a = mod(an + sect * 0.5, sect) - sect * 0.5;
	vec2 f = vec2(cos(a), abs(sin(a))) * r;
	float d = abs(f.y);
	float br = 1e3;
	for (int k = 1; k < 3; k++) {
		float bx = R * (0.3 + 0.28 * float(k));
		vec2 rel = f - vec2(bx, 0.0);
		vec2 dir = vec2(0.5, 0.866);
		float along = clamp(dot(rel, dir), 0.0, R * (0.42 - 0.12 * float(k)));
		br = min(br, length(rel - dir * along));
	}
	d = min(d, br);
	float inside = 1.0 - smoothstep(R * 0.92, R * 1.05, r);
	return clamp(1.0 - d / max(R * 0.09, 0.6), 0.0, 1.0) * inside;
}

// Geada que se ramifica (samambaia de gelo): 0..1. `p` em px, `s` = escala dos ramos (px), `seed`. Linhas em ângulos de 60°.
float ic_fern(vec2 p, float s, float seed) {
	vec2 cell = floor(p / (s * 2.0));
	float h = dk_hash(cell + seed * 7.0);
	float ang = floor(h * 6.0) * 1.0471976 + (h - 0.5) * 0.4;
	vec2 c = (cell + 0.5) * s * 2.0;
	vec2 rel = dk_rot(p - c, -ang);
	float trunk = abs(rel.y) + max(abs(rel.x) - s * 1.1, 0.0);
	float xm = mod(rel.x + s * 2.0, s * 0.5) - s * 0.25;
	float branch = abs(abs(rel.y) - abs(xm) * 1.7) + max(abs(rel.y) - s * 0.45 * (1.0 - abs(rel.x) / (s * 1.2)), 0.0);
	branch = max(branch, abs(rel.x) - s * 1.0);
	float d = min(trunk, branch);
	return clamp(1.0 - d / 0.9, 0.0, 1.0);
}

// Neve em pó: tufos de pó claro (0..1) que andam com o vento `wind`.
float ic_powder(vec2 p, float clock, float seed, vec2 wind) {
	float n = dk_fbm(p * 0.06 + wind * clock + seed * 13.0);
	return smoothstep(0.42, 0.78, n);
}

// Flocos pequenos que piscam: cada célula de `cell` px tem um floco num ponto sorteado; 0..1.
float ic_specks(vec2 p, float cell, float clock, float seed) {
	vec2 id = floor(p / cell);
	vec2 f = p - (id + 0.5) * cell;
	float h = dk_hash(id + seed * 31.0);
	vec2 off = (vec2(dk_hash(id + 3.1), dk_hash(id + 7.7)) - 0.5) * cell * 0.7;
	float d = length(f - off);
	float tw = 0.5 + 0.5 * sin(clock * 6.0 + h * 40.0);
	return exp(-d * d / 1.4) * step(0.55, h) * tw;
}
