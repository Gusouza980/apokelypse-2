shader_type canvas_item;
render_mode unshaded;

// Parte viva da bateria da tela de loading (plano 2026-12-03-loading-pikachu). A carcaça vem pintada
// (BatteryPainter); aqui, em px de arte da textura: as células atrás do vidro (acendem uma a uma, a
// atual enche de baixo para cima com a superfície ondulando), o reflexo do vidro, o estalo da célula
// que acabou de acender, os arcos que correm pela borda de cima, o halo que pulsa com a carga e o
// clarão de bateria completa. Medidas iguais às constantes de BatteryPainter.

#include "res://shaders/electric_common.gdshaderinc"

uniform float charge = 0.0;
uniform float clock = 0.0;
uniform float flash = 0.0;
uniform int cells = 10;
uniform vec2 cell_origin = vec2(26.0, 17.0);
uniform vec2 cell_size = vec2(4.0, 22.0);
uniform float cell_step = 5.0;
uniform vec4 glass = vec4(25.0, 15.0, 52.0, 26.0);
uniform int pop_cell = -1;
uniform float pop_age = 9.0;
uniform vec2 arc_span = vec2(14.0, 88.0);
uniform float arc_y = 6.0;

const vec3 CELL_LO = vec3(1.0, 0.55, 0.16);  // laranja-quente
const vec3 CELL_MID = vec3(1.0, 0.85, 0.12); // amarelo-elétrico
const vec3 CELL_HI = vec3(0.45, 0.95, 1.0);  // ciano
const vec3 GHOST = vec3(0.055, 0.115, 0.13);
const vec3 HALO = vec3(1.0, 0.86, 0.30);

vec3 cell_col(float f) {
	return f < 0.5 ? mix(CELL_LO, CELL_MID, f * 2.0) : mix(CELL_MID, CELL_HI, (f - 0.5) * 2.0);
}

void fragment() {
	vec2 ts = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 p = floor(UV * ts);
	vec4 base = texture(TEXTURE, UV);
	vec3 col = base.rgb;
	float a = base.a;
	float n = float(cells);
	bool in_glass = p.x >= glass.x && p.y >= glass.y && p.x < glass.x + glass.z && p.y < glass.y + glass.w;
	if (in_glass) {
		float rel = p.x - cell_origin.x;
		float i = floor(rel / cell_step);
		float lx = rel - i * cell_step;
		float ry = p.y - cell_origin.y;
		if (i >= 0.0 && i < n && lx < cell_size.x && ry >= 0.0 && ry < cell_size.y) {
			float level = clamp(charge * n - i, 0.0, 1.0);
			float rows = cell_size.y;
			float from_bottom = rows - 1.0 - ry; // 0 na linha de baixo
			// Superfície do líquido de energia: ondula um pixel enquanto enche.
			float wave = level < 1.0 ? floor(sin(clock * 9.0 + lx * 1.3) * 0.9 + 0.5) : 0.0;
			float fill = level * rows + wave * step(0.02, level);
			vec3 cc = cell_col(i / max(n - 1.0, 1.0));
			if (from_bottom < fill) {
				vec3 lit = cc;
				if (lx == 0.0) lit = mix(cc, vec3(1.0), 0.45);
				if (lx == cell_size.x - 1.0) lit *= 0.72;
				// Bolhas de luz subindo e uma varredura brilhante de baixo para cima.
				float scan = fract(clock * 1.3 - ry * 0.045 + i * 0.11);
				if (scan < 0.06) lit = mix(lit, vec3(1.0), 0.55);
				float bub = hash3(i, lx, floor(clock * 6.0 + ry * 0.35));
				if (bub > 0.93 && lx > 0.0 && lx < cell_size.x - 1.0) lit = mix(lit, vec3(1.0), 0.5);
				if (from_bottom >= fill - 1.0 && level < 1.0) lit = mix(lit, vec3(1.0), 0.65);
				// Cheia: pulso de brilho geral.
				if (charge >= 1.0) lit = mix(lit, vec3(1.0), 0.18 + 0.12 * sin(clock * 10.0 + i));
				col = lit;
			} else {
				col = GHOST + (lx == 0.0 ? 0.025 : 0.0) + (ry == 0.0 ? 0.03 : 0.0);
			}
			if (int(i) == pop_cell && pop_age < 0.2) col = mix(col, vec3(1.0), 1.0 - pop_age / 0.2);
		}
		// Reflexo do vidro: duas faixas diagonais.
		float dg = mod(p.x - p.y + 7.0, 40.0);
		if (dg < 3.0) col = mix(col, vec3(0.85, 1.0, 1.0), 0.20);
		else if (dg >= 4.0 && dg < 5.0) col = mix(col, vec3(0.85, 1.0, 1.0), 0.12);
	}
	if (a > 0.5) {
		col = mix(col, vec3(1.0, 0.98, 0.86), flash * (in_glass ? 0.75 : 0.5));
	} else {
		// Halo: pixel vazio a até 2 px da bateria, pontilhado, pulsando com a carga.
		vec2 tp = TEXTURE_PIXEL_SIZE;
		float near = texture(TEXTURE, UV + vec2(tp.x * 2.0, 0.0)).a + texture(TEXTURE, UV - vec2(tp.x * 2.0, 0.0)).a
			+ texture(TEXTURE, UV + vec2(0.0, tp.y * 2.0)).a + texture(TEXTURE, UV - vec2(0.0, tp.y * 2.0)).a;
		if (near > 0.0) {
			float pulse = 0.5 + 0.5 * sin(clock * 6.0);
			float g = (0.10 + 0.32 * charge * (0.6 + 0.4 * pulse)) + flash * 0.7;
			float dith = mod(p.x + p.y, 2.0) == 0.0 || flash > 0.3 ? 1.0 : 0.6;
			col = mix(HALO, vec3(1.0), flash);
			a = clamp(g * dith, 0.0, 1.0);
		}
	}
	// Arcos que correm pela borda de cima (mais arcos com mais carga; todos no clarão).
	float frame = floor(clock * 24.0);
	float arcs = 1.0 + floor(charge * 2.0) + flash * 2.0;
	for (int k = 0; k < 4; k++) {
		if (float(k) >= arcs) break;
		float span = arc_span.y - arc_span.x;
		float head = arc_span.x + floor(fract(clock * (0.45 + 0.1 * float(k)) + float(k) * 0.29) * span);
		float lx = p.x - head;
		if (lx >= 0.0 && lx < 10.0) {
			float ay = arc_y + floor(hash3(p.x, frame, float(k)) * 3.0) - 1.0;
			if (p.y == ay) {
				col = lx < 2.0 ? C5 : (lx < 6.0 ? C4 : C3);
				a = 1.0;
			}
		}
	}
	COLOR = vec4(col, a);
}
