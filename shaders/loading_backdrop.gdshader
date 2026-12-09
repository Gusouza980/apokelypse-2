shader_type canvas_item;
render_mode unshaded;

// Fundo da tela de loading (plano 2026-12-03-loading-pikachu): clareira à noite em pixel art na grade
// de arte da tela (`art` px de tela por px de arte). Céu em faixas pontilhadas, estrelas, lua crescente,
// duas fileiras de pinheiros em silhueta, chão com tufos, sombras do Pikachu e da bateria, o cabo que
// sai do polo da bateria (com pulsos de carga), a luz da bateria no chão, pirilampos e vinheta.
// Um único quad de tela cheia; o relógio vem do script (`clock`), não de TIME, para retomar sem salto
// depois dos quadros travados do carregamento.

uniform vec2 rect_size = vec2(1280.0, 720.0);
uniform vec2 origin = vec2(0.0); // canto do palco, em px de arte, dentro do retângulo
uniform float art = 4.0;
uniform float clock = 0.0;
uniform float charge = 0.0;
uniform float flash = 0.0;
uniform float ground_y = 172.0;
uniform vec2 glow_pos = vec2(246.0, 148.0);
uniform vec2 pika_pos = vec2(120.0, 172.0);
uniform vec2 battery_span = vec2(196.0, 296.0);
uniform vec2 nub = vec2(303.0, 147.0);

const vec3 SKY0 = vec3(0.020, 0.035, 0.055);
const vec3 SKY1 = vec3(0.035, 0.060, 0.085);
const vec3 SKY2 = vec3(0.055, 0.095, 0.110);
const vec3 SKY3 = vec3(0.090, 0.140, 0.135);
const vec3 SKY4 = vec3(0.165, 0.180, 0.150);
const vec3 FAR_TREE = vec3(0.050, 0.100, 0.090);
const vec3 NEAR_TREE = vec3(0.025, 0.058, 0.045);
const vec3 GROUND0 = vec3(0.150, 0.250, 0.135);
const vec3 GROUND1 = vec3(0.090, 0.170, 0.100);
const vec3 GROUND2 = vec3(0.060, 0.120, 0.075);
const vec3 GROUND3 = vec3(0.040, 0.082, 0.052);
const vec3 SHADOW = vec3(0.018, 0.038, 0.026);
const vec3 GLOW = vec3(1.0, 0.82, 0.25);
const vec3 MOON = vec3(0.98, 0.95, 0.78);
const vec3 MOON_DK = vec3(0.80, 0.76, 0.58);
const vec3 CABLE = vec3(0.045, 0.050, 0.060);
const vec3 CABLE_HI = vec3(0.20, 0.24, 0.28);

float h1(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Matriz de Bayer 4x4 (0..1) para o pontilhado das faixas.
float bayer2(vec2 a) {
	a = floor(a);
	return fract(dot(a, vec2(0.5, a.y * 0.75)));
}

float bayer4(vec2 a) {
	return bayer2(0.5 * a) * 0.25 + bayer2(a);
}

vec3 sky_band(int i) {
	if (i <= 0) return SKY0;
	if (i == 1) return SKY1;
	if (i == 2) return SKY2;
	if (i == 3) return SKY3;
	return SKY4;
}

// Fileira de pinheiros: cada célula de `cell` px tem uma árvore em camadas de galhos. Devolve 1 dentro.
float pines(vec2 p, float cell, float base, float tall, float seed) {
	float hit = 0.0;
	float c0 = floor(p.x / cell);
	for (int k = -1; k <= 1; k++) {
		float c = c0 + float(k);
		float hx = h1(vec2(c, seed));
		float cx = c * cell + cell * 0.5 + (hx - 0.5) * cell * 0.4;
		float top = base - tall * (0.55 + 0.45 * h1(vec2(seed, c)));
		float depth = p.y - top;
		if (depth < 0.0 || p.y > base + 2.0) continue;
		// Galhos: a largura cresce com a profundidade e recua a cada degrau de 5 px.
		float w = depth * 0.42 + 1.0 - mod(depth, 5.0) * 0.35;
		if (abs(p.x - cx) <= w) hit = 1.0;
	}
	return hit;
}

void fragment() {
	vec2 p = floor(UV * rect_size / art) - origin;
	float d = bayer4(p + origin);
	vec3 col;
	float tw_top = ground_y;
	// Tufos de capim sobre a linha do chão.
	float tuft = h1(vec2(p.x, 3.0)) > 0.72 ? floor(h1(vec2(p.x, 7.0)) * 3.0) + 1.0 : 0.0;
	if (p.y < ground_y - tuft) {
		float t = clamp(p.y / ground_y, 0.0, 1.0);
		int i = int(clamp(floor(t * 4.6 + (d - 0.5) * 0.9 + 0.2), 0.0, 4.0));
		col = sky_band(i);
		// Estrelas que piscam, só no alto.
		float sh = h1(p);
		if (t < 0.62 && sh > 0.9965) {
			float tw = 0.5 + 0.5 * sin(clock * (2.0 + sh * 3.0) + sh * 60.0);
			col = mix(col, vec3(0.85, 0.92, 1.0), 0.35 + 0.55 * tw);
		}
		// Lua crescente com halo.
		vec2 m = p - vec2(48.0, 30.0);
		float md = length(m + 0.5);
		float cut = length(m + 0.5 - vec2(5.0, -3.0));
		if (md < 12.0 && cut > 10.5) {
			col = (m.x + m.y < -6.0) ? MOON : MOON_DK;
		} else if (md < 15.0 && md >= 12.0 && d < 0.35) {
			col = mix(col, MOON, 0.10);
		}
		// Duas fileiras de pinheiros (a de trás mais azulada).
		if (pines(p, 13.0, ground_y - 5.0, 38.0, 3.0) > 0.0) col = FAR_TREE;
		if (pines(p + vec2(7.0, 0.0), 19.0, ground_y + 1.0, 50.0, 11.0) > 0.0) col = NEAR_TREE;
		// Fiapo de neblina na base das árvores.
		float fog = smoothstep(ground_y - 22.0, ground_y - 2.0, p.y);
		if (fog * 0.8 > d) col = mix(col, SKY3, 0.35);
	} else {
		float g = p.y - ground_y;
		float k = g + (d - 0.5) * 3.0;
		col = k < 1.0 ? GROUND0 : (k < 5.0 ? GROUND1 : (k < 14.0 ? GROUND2 : GROUND3));
		if (p.y < ground_y) col = GROUND1; // tufo
		float sp = h1(p + 17.0);
		if (sp > 0.94 && g > 1.0) col *= sp > 0.97 ? 1.35 : 0.75;
		// Sombras: elipse do Pikachu e faixa da bateria.
		vec2 ps = (p + 0.5 - pika_pos) / vec2(8.0, 2.2);
		if (dot(ps, ps) < 1.0) col = SHADOW;
		vec2 bc = vec2((battery_span.x + battery_span.y) * 0.5, ground_y + 1.5);
		vec2 bs = (p + 0.5 - bc) / vec2((battery_span.y - battery_span.x) * 0.5 + 4.0, 3.4);
		if (dot(bs, bs) < 1.0) col = SHADOW;
	}
	// Cabo do polo positivo: cai até o chão e segue para a direita, com pulsos de carga correndo.
	if (p.x > nub.x) {
		float u = clamp((p.x - nub.x) / 26.0, 0.0, 1.0);
		float cy = mix(nub.y, ground_y + 4.0, u * u * (3.0 - 2.0 * u)) + floor(sin(p.x * 0.09) * 1.2) * step(1.0, u);
		cy = floor(cy);
		if (p.y == cy || p.y == cy + 1.0) {
			col = p.y == cy ? CABLE_HI : CABLE;
			float pulse = fract((p.x - nub.x) / 36.0 - clock * 1.4);
			if (charge > 0.05 && pulse < 0.12 * (0.3 + charge)) col = mix(GLOW, vec3(1.0), p.y == cy ? 0.5 : 0.0);
		}
	}
	// Luz da bateria no chão e no ar em volta (pulsa com a carga), em 4 degraus pontilhados.
	float pulse_c = 0.85 + 0.15 * sin(clock * 7.0);
	float power = (0.22 + 0.78 * charge) * pulse_c + flash * 1.6;
	vec2 gd = (p + 0.5 - glow_pos) * vec2(1.0, p.y >= ground_y ? 3.2 : 1.25);
	float gl = clamp(1.0 - length(gd) / 90.0, 0.0, 1.0) * power;
	float lv = floor(gl * 4.0 + d * 0.9) / 4.0;
	col += GLOW * lv * 0.22;
	// Pirilampos: um por célula de 36x24 (ou nenhum), passeando e piscando.
	vec2 cell = vec2(30.0, 20.0);
	vec2 ci = floor(p / cell);
	float fh = h1(ci + 31.0);
	if (fh > 0.5 && ci.y >= 1.0 && ci.y <= 7.0) {
		vec2 fp = ci * cell + cell * 0.5 + vec2(sin(clock * 0.8 + fh * 40.0) * 11.0, cos(clock * 1.1 + fh * 23.0) * 6.0);
		fp = floor(fp);
		vec2 q = abs(p - fp);
		float blink = clamp(0.5 + 0.8 * sin(clock * 2.3 + fh * 70.0), 0.0, 1.0);
		vec3 fc = fh > 0.8 ? vec3(0.62, 1.0, 0.95) : vec3(0.92, 1.0, 0.45);
		if (q.x + q.y < 0.5) col = mix(col, fc, blink);
		else if (q.x + q.y < 1.5) col = mix(col, fc, blink * 0.4);
	}
	// Vinheta em degraus.
	vec2 v = (UV - 0.5) * vec2(1.0, 0.85);
	float vig = smoothstep(0.32, 0.75, length(v));
	col *= 1.0 - floor(vig * 4.0 + d * 0.8) / 4.0 * 0.55;
	// Clarão de bateria completa: estouro de luz em volta da bateria, quase nada no resto da tela.
	float burst = clamp(1.0 - length((p + 0.5 - glow_pos) * vec2(1.0, 1.3)) / 150.0, 0.0, 1.0);
	col += vec3(1.0, 0.92, 0.6) * floor((burst * burst * flash) * 5.0 + d) / 5.0 * 0.45;
	col = mix(col, vec3(1.0, 0.97, 0.82), flash * 0.05);
	COLOR = vec4(col, 1.0);
}
