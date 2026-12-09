// Peças comuns dos golpes de Fada (plano 2026-12-07-golpes-fada, T6): paleta, brilho de 4 pontas, coração, pétala, crescente,
// ruído e composição. Desenho liso do Godot (sem células de 2 px): bordas suavizadas em ~1 px e brilho somado. Usado por
// fx_fairy_type.gdshader e shot_blob.gdshader. Composição em alfa pré-multiplicado: `fy_over` pinta por cima, `fy_glow` soma
// luz sem cobrir (com render_mode blend_premul_alpha a soma vira brilho aditivo; no shot_blob, que é blend_mix, vira cor clara).
// Paleta: rosa, prata e lavanda, com branco rosado nos brilhos; menta só na cura do Beijo; dourado pálido só nos pares. Sem
// laranja de fogo.

const float FY_TAU = 6.2831853;
const vec3 FY_ROSE = vec3(1.0, 0.36, 0.66);     // rosa forte
const vec3 FY_PINK = vec3(1.0, 0.62, 0.82);     // rosa
const vec3 FY_BLUSH = vec3(1.0, 0.87, 0.94);    // branco rosado
const vec3 FY_SILVER = vec3(0.86, 0.89, 0.97);  // prata
const vec3 FY_LAVENDER = vec3(0.74, 0.62, 1.0); // lavanda
const vec3 FY_LILAC = vec3(0.52, 0.38, 0.84);   // lilás (sombra)
const vec3 FY_PLUM = vec3(0.30, 0.13, 0.36);    // contorno escuro
const vec3 FY_MINT = vec3(0.55, 1.0, 0.78);     // cura
const vec3 FY_GOLD = vec3(1.0, 0.89, 0.6);      // dourado pálido (pares)
const vec3 FY_DUST = vec3(0.96, 0.88, 0.92);    // poeira rosada da briga
const vec3 FY_DUST_DARK = vec3(0.64, 0.54, 0.70);

float fy_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float fy_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 s = f * f * (3.0 - 2.0 * f);
	float a = fy_hash(i);
	float b = fy_hash(i + vec2(1.0, 0.0));
	float c = fy_hash(i + vec2(0.0, 1.0));
	float d = fy_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, s.x), mix(c, d, s.x), s.y);
}

float fy_fbm(vec2 p) {
	return fy_noise(p) * 0.55 + fy_noise(p * 2.1 + 7.3) * 0.3 + fy_noise(p * 4.3 + 1.7) * 0.15;
}

vec2 fy_rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

float fy_ease(float x) {
	x = clamp(x, 0.0, 1.0);
	return 1.0 - (1.0 - x) * (1.0 - x);
}

// Cobertura 0..1 de uma distância com sinal `d` (px; < 0 dentro), borda suave de `w` px.
float fy_fill(float d, float w) {
	return clamp(0.5 - d / max(w, 0.001), 0.0, 1.0);
}

// Linha: cobertura de |d| < `half` px.
float fy_line(float d, float half_w) {
	return clamp(half_w + 0.5 - abs(d), 0.0, 1.0);
}

// Brilho de 4 pontas (estrela de cintilância) de raio `R` px: 0..1, mais forte no miolo.
float fy_sparkle(vec2 p, float R) {
	vec2 a = abs(p) / max(R, 0.001);
	float arms = max(max(0.0, 1.0 - (a.x * 7.0 + a.y)), max(0.0, 1.0 - (a.y * 7.0 + a.x)));
	float core = max(0.0, 1.0 - length(a) * 3.0);
	return clamp(arms * arms * 1.6 + core * core * 1.4, 0.0, 1.0);
}

// Quatro raios em cruz (eixos do plano `p`), comprimento `L` e meia largura `w` px na base, afinando até a ponta: 0..1.
float fy_rays4(vec2 p, float L, float w) {
	vec2 a = abs(p);
	float rx = max(0.0, 1.0 - a.x / max(L, 0.001));
	float ry = max(0.0, 1.0 - a.y / max(L, 0.001));
	float kx = rx * clamp(1.0 - a.y / max(w * rx, 0.05), 0.0, 1.0);
	float ky = ry * clamp(1.0 - a.x / max(w * ry, 0.05), 0.0, 1.0);
	return max(kx, ky);
}

// Coração com a ponta para baixo (tela), largura ~2·S, centro em p = 0. Distância com sinal em px.
float fy_heart(vec2 p, float S) {
	vec2 q = vec2(abs(p.x), -p.y) / max(S, 0.001) * 0.9 + vec2(0.0, 0.55);
	float d;
	if (q.y + q.x > 1.0) {
		d = length(q - vec2(0.25, 0.75)) - 0.35355;
	} else {
		vec2 a = q - vec2(0.0, 1.0);
		vec2 b = q - 0.5 * max(q.x + q.y, 0.0);
		d = sqrt(min(dot(a, a), dot(b, b))) * sign(q.x - q.y);
	}
	return d * S / 0.9;
}

// Pétala (lente alongada em +x, ponta na frente): distância aproximada com sinal em px.
float fy_petal(vec2 p, float L, float W) {
	float x = clamp(p.x / L, -1.0, 1.0);
	float half_w = W * (1.0 - x * x) * (p.x > 0.0 ? 1.0 : 0.8 + 0.2 * (1.0 + x));
	float dx = abs(p.x) - L;
	return max(abs(p.y) - half_w, dx);
}

// Crescente de raio `R` com a boca para −x (a lua da Explosão Lunar). Distância com sinal em px.
float fy_crescent(vec2 p, float R, float bite) {
	float outer = length(p) - R;
	float inner = length(p - vec2(-R * bite, 0.0)) - R * 0.92;
	return max(outer, -inner);
}

// Estrela de 5 pontas de raio `R` (< 0 dentro), ponta para cima.
float fy_star5(vec2 v, float R) {
	v /= max(R, 0.001);
	float an = 0.6283185;
	float a = mod(atan(v.x, -v.y) + an, 2.0 * an) - an;
	vec2 w = length(v) * vec2(cos(a), abs(sin(a))) - vec2(1.0, 0.0);
	vec2 e = vec2(0.42 * cos(an), 0.42 * sin(an)) - vec2(1.0, 0.0);
	float t = clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
	float dd = length(w - e * t);
	return ((w.x * e.y - w.y * e.x) < 0.0 ? -dd : dd) * R;
}

// Composição em alfa pré-multiplicado.
void fy_over(inout vec4 acc, vec3 col, float a) {
	a = clamp(a, 0.0, 1.0);
	acc = acc * (1.0 - a) + vec4(col * a, a);
}

void fy_glow(inout vec4 acc, vec3 col, float k) {
	acc.rgb += col * max(k, 0.0);
}
