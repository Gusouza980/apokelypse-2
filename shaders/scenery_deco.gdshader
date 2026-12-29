shader_type canvas_item;

// Decoração do mapa em lote (plano 2026-11-29-visual-cenario, 2.3). Uma instância por peça.
// INSTANCE_CUSTOM = (célula do atlas, força do balanço, pé x, pé y em px de mundo).
// O balanço desloca cada linha por pixels inteiros (como tree_sway); perto do jogador (push)
// a ponta se inclina para longe dele. Nuvens escurecem junto com o chão.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 push = vec2(1.0e6, 1.0e6);
uniform float push_radius = 34.0;
// Tema do local (plano kanto K2): tom que multiplica o mato (a mata é mais escura) e a célula dos cogumelos que brilham
// (pulsam devagar, cada touceira na sua fase; -1 = nenhuma).
uniform vec3 deco_tint = vec3(1.0);
uniform int glow_cell = -1;
// Ginásio elétrico (plano kanto K5b): bit por célula com lâmpada; nessas peças o pixel de alfa 0,75 (LAMP_A de
// scenery_deco.gd) é a lâmpada, que pisca acesa/apagada, cada peça na sua fase.
uniform int blink_mask = 0;
// Cinnabar (plano kanto K5f): bit por célula a partir da 32 (bit = célula − 32) com brasa; o pixel de alfa 0,75 pulsa devagar
// entre a brasa apagada e acesa (fumarola, rachas da rocha de magma), cada peça na sua fase.
uniform int ember_mask = 0;
// Caverna Cerúlea (plano kanto K7): a célula da pedra que flutua (-1 = nenhuma). Ela sobe 0 a 2 px de arte em vaivém, cada uma
// na sua fase; os pixels de alfa < 0,5 da célula (a sombra) ficam no chão.
uniform sampler2D formations : source_color, filter_nearest, repeat_disable;
uniform int float_cell = -1;
// Musgo roxo de Fuchsia (2026-12-11; -1 = nenhum): metade das almofadas espelhada (variedade sem outra célula), a almofada
// afunda 1 px de arte quando o jogador está em cima, um brilho de vento corre pelo musgo em faixas presas ao mundo (as
// almofadas vizinhas brilham juntas, como um tapete) e as cápsulas de esporo (alfa 0,75) pulsam devagar, cada uma na sua fase.
uniform int moss_cell = -1;
uniform int moss_cell_b = -1; // a segunda almofada (MOSS_B), mesmo tratamento
// Usina: a célula grande com o atlas dela; cd.y = peça + 32 × setor (gerador + 1; 0 = fora de setor). Os pixels de alfa 0,85
// são lâmpadas: as do setor acendem com o gerador (bit em plant_lit); as outras estão mortas, menos algumas que falham.
uniform bool plant = false;
uniform bool foam_set = false; // Ilhas Espuma: cd.y é só a peça (mais de 32, sem setor)
uniform int plant_lit = 0;
// Estrada Vitória: a peça do braseiro (três quadros seguidos no atlas); alfa 0,85 é brasa, que pulsa sempre (-1 = outro mapa).
uniform int fire_piece = -1;
// Torre Sprout: a peça do sino (parado, pendendo a oeste, pendendo a leste). Os do lado `bell_ring` (rumo; zero = nenhum) do
// pilar tocam; as folhas das lanternas (alfa 0,85) passam do fogo ao fogo-fátuo com `lamp_ghost`.
uniform int bell_piece = -1;
uniform vec2 bell_ring = vec2(0.0);
uniform vec2 bell_mid = vec2(0.0);
uniform float lamp_ghost = 0.0;
// Lago da Fúria: o nível da água (-1 = outro mapa). cd.y = peça + 32 × altura do chão no pé (0 a 63: o dado da instância é meia precisão): o que está abaixo do
// nível fica debaixo d'água, com a linha da superfície em volta da peça.
uniform float rage_level = -1.0;
// Torre Sino: cd.y = peça + 64 × número do sino (0 = outra peça). Estado de cada sino em bell_state: 0 pronto, 1 tocando, 2 descansando,
// 3 aceso pelo fogo sagrado.
uniform bool belfry = false;
uniform float bell_state[24];
const float CELL = 16.0;

// Profundidade do HD-2D (ClearingMap.set_depth_style): o mato dentro da sombra longa de árvore ou muro escurece com o chão, senão
// tapa a sombra. Medida por canto da peça, na linha do pé, e pontilhada no fragmento. map_tex e veil são os do terreno.
uniform bool f_depth = false;
uniform sampler2D map_tex : filter_nearest, repeat_disable;
uniform ivec2 map_size = ivec2(128, 80);
uniform vec3 veil = vec3(0.0, 0.0, -1.0);
const int ART = 16;
const int WALL = 1;

varying vec4 cd;
varying vec4 tint;
varying float shaded;

vec4 land_at(ivec2 t) {
	return texelFetch(map_tex, t - map_size * ivec2(floor(vec2(t) / vec2(map_size))), 0);
}

int kind_at(ivec2 t) {
	return int(land_at(t).r * 255.0 + 0.5);
}

bool tree_at(ivec2 t) {
	return land_at(t).g > 0.5;
}

#include "res://shaders/low_sun.gdshaderinc"

void vertex() {
	cd = INSTANCE_CUSTOM;
	tint = COLOR;
	shaded = 0.0;
	if (f_depth) {
		vec2 foot = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy / SC_PX + vec2((0.5 - UV.x) * 6.0, (1.0 - UV.y) * CELL - 1.5);
		ivec2 ap = ivec2(floor(foot));
		ivec2 tile = ivec2(floor(foot / float(ART)));
		shaded = max(long_tree_shadow(ap, 0.5), long_wall_shadow(tile, ap - tile * ART, 0.5));
	}
}

void fragment() {
	vec2 tp = floor(UV * CELL);
	vec2 base = cd.zw;
	float h = (CELL - 1.0 - tp.y) / (CELL - 1.0); // 0 no pé, 1 no topo
	float bend = h * h;
	float t = TIME;
	float ph = sc_hash(ivec2(base), 61) * 6.2832;
	float sw = sin(t * 2.2 + ph) * 0.5 + sc_gust(base, t) * 1.4;
	vec2 away = base - push;
	float dist = length(away);
	float lean = 0.0;
	if (dist < push_radius && cd.y > 0.0) {
		lean = (away.x >= 0.0 ? 1.0 : -1.0) * (1.0 - dist / push_radius) * 4.0;
	}
	float off = round((sw * cd.y * 1.4 + lean) * bend);
	float sx = tp.x - off;
	vec4 c = vec4(0.0);
	int cell_i = int(cd.x + 0.5);
	bool moss = cell_i == moss_cell || cell_i == moss_cell_b;
	float sy0 = tp.y;
	if (moss) {
		if (sc_hash(ivec2(base), 62) < 0.5) {
			sx = CELL - 1.0 - sx;
		}
		if (dist < push_radius * 0.6 && tp.y < 13.0) {
			sy0 = tp.y - 1.0; // pisada: o alto da almofada desce 1 px
		}
	}
	int column = cell_i - float_cell + 1;
	bool cave = float_cell >= 0 && column >= 0 && column < 4;
	if (cave && plant) {
		int code = int(cd.y + 0.5);
		float ground = float(code >> 5) / 63.0;
		if (rage_level >= 0.0) code = code & 31;
		int bell_no = belfry ? code >> 6 : 0;
		if (belfry) code = code & 63;
		int piece = foam_set ? code : code & 31;
		int sector = foam_set ? 0 : code >> 5;
		if (piece == bell_piece && dot(bell_ring, bell_ring) > 0.0 && dot(normalize(base - bell_mid), bell_ring) > 0.72) piece += int(mod(floor(t * 9.0 + ph), 4.0)) == 0 ? 0 : (int(mod(floor(t * 9.0 + ph), 4.0)) == 2 ? 0 : (int(mod(floor(t * 9.0 + ph), 4.0)) == 1 ? 1 : 2));
		if (piece == fire_piece) piece += int(mod(floor(t * 7.0 + ph * 5.0), 3.0));
		c = texelFetch(formations, ivec2(floor(UV * vec2(96.0, 80.0))) + ivec2((piece & 3) * 96, (piece >> 2) * 80), 0);
		if (rage_level >= 0.0 && ground < rage_level) {
			// Água em volta da peça: 0,01 de fundura = 0,55 px de arte de peça coberta.
			vec2 q = floor(UV * vec2(96.0, 80.0));
			float top = 58.0 - (rage_level - ground) * 55.0 + round(sin(t * 2.0 + q.x * 0.35 + ph) * 0.8);
			if (q.y > top && c.a > 0.02) {
				if (c.a > 0.5 && q.y < top + 2.0) c = vec4(0.70, 0.86, 0.84, 1.0);
				else c = vec4(mix(c.rgb, vec3(0.075, 0.180, 0.225), 0.72), c.a > 0.5 ? max(0.0, 0.78 - (q.y - top) * 0.035) : 0.0);
			}
		}
		if (bell_no > 0) {
			float st = bell_state[bell_no - 1];
			if (st > 0.5 && st < 1.5) piece += int[4](1, 0, 2, 0)[int(mod(floor(t * 11.0), 4.0))];
			if (st > 0.5 && st < 1.5) c = texelFetch(formations, ivec2(floor(UV * vec2(96.0, 80.0))) + ivec2((piece & 3) * 96, (piece >> 2) * 80), 0);
			if (st > 1.5 && st < 2.5 && c.a > 0.9) c.rgb = mix(vec3(dot(c.rgb, vec3(0.3, 0.55, 0.15))), c.rgb, 0.45) * 0.74;
		}
		bool live = sector > 0 && ((plant_lit >> (sector - 1)) & 1) != 0;
		if (bell_piece >= 0) {
			if (c.a > 0.8 && c.a < 0.9) c.rgb = mix(c.rgb, c.bgr * vec3(0.95, 0.95, 1.05) + vec3(0.12, 0.06, 0.0), lamp_ghost) * (0.90 + 0.14 * floor(sc_noise(vec2(ph * 9.0, floor(t * 7.0)), 66) * 3.0) * 0.5);
			if (c.a > 0.7) c.a = 1.0;
			c.rgb *= mix(vec3(1.0), vec3(0.74, 0.76, 1.02), lamp_ghost);
		} else if (fire_piece >= 0) {
			if (c.a > 0.8 && c.a < 0.9) c.rgb *= 0.78 + 0.30 * floor(sc_noise(floor(UV * vec2(24.0, 40.0)) + floor(t * 5.0) * 0.4, 65) * 3.0) * 0.5;
			if (c.a > 0.7) c.a = 1.0;
		} else if (c.a > 0.8 && c.a < 0.9) {
			float beat = fract(floor(t * 8.0) * 0.137 + ph);
			bool on = live ? beat > 0.08 : (sector == 0 && ph > 4.0 && beat > 0.8);
			c = vec4(on ? c.rgb * 1.25 : c.rgb * 0.24, 1.0);
		} else if (live) {
			c.rgb *= vec3(1.3, 1.2, 0.98); // a luz do setor bate na máquina
		}
	} else if (cave) {
		vec2 q = floor(UV * vec2(96.0, 80.0));
		if (cd.y >= 2.0) q.x = 95.0 - q.x;
		// Só o fragmento suspenso acompanha a oscilação, preservando o leito de pedra.
		if (column == 1 && q.y < 53.0) q.y += floor(1.5 + 1.4 * sin(t * 1.15 + ph));
		q += vec2(float(column) * 96.0, mod(cd.y, 2.0) * 80.0);
		c = texture(formations, (q + 0.5) / vec2(textureSize(formations, 0)));
		float shine = max(c.g, c.b);
		c.rgb *= 0.84 + smoothstep(0.44, 0.96, shine) * (0.14 + 0.18 * sin(t * 1.7 + ph - q.y * 0.13));
	} else if (sx >= 0.0 && sx < CELL && sy0 >= 0.0) {
		vec2 atlas = vec2(textureSize(TEXTURE, 0));
		c = texture(TEXTURE, (vec2(cd.x * CELL + sx, sy0) + 0.5) / atlas);
	}
	vec2 w = base + (UV - vec2(0.5, 1.0)) * CELL * SC_PX;
	if (c.a > 0.5 && dot(wx_look, vec4(1.0)) > 0.0) {
		// Capim e flores: a ponta (alto da célula) pega a neve primeiro; preso ao pé da peça, não ao balanço.
		c.rgb = sc_weather(c.rgb, ivec2(vec2(sx, tp.y) + floor(base / SC_PX)), h * 0.8, false, t);
	}
	if (cave) {
		c.rgb *= deco_tint;
	} else if (cell_i >= 32 && ((ember_mask >> (cell_i - 32)) & 1) != 0 && c.a > 0.6 && c.a < 0.9) {
		float pulse = 0.5 + 0.5 * sin(t * 1.4 + ph);
		c = vec4(c.rgb * mix(0.55, 1.45, pulse), 1.0);
	} else if (((blink_mask >> cell_i) & 1) != 0 && c.a > 0.6 && c.a < 0.9) {
		float on = step(0.45, fract(t * 1.1 + ph * 0.159));
		c = vec4(c.rgb * mix(0.35, 1.55, on), 1.0);
	} else if (moss) {
		ivec2 ap = ivec2(floor(w / SC_PX));
		if (c.a > 0.6 && c.a < 0.9) {
			float pulse = 0.5 + 0.5 * sin(t * 1.6 + ph + float(ap.x) * 0.9);
			c = vec4(c.rgb * mix(0.75, 1.35, pulse), 1.0);
		} else if (c.a > 0.95) {
			// Tom de cada almofada e a faixa de vento que corre devagar pelo tapete (pontilhada na borda).
			c.rgb *= 0.9 + 0.2 * sc_hash(ivec2(base), 63);
			float wave = sin(dot(w, vec2(0.018, 0.011)) - t * 1.1 + sc_noise(w / 90.0, 64) * 5.0) * 0.5 + 0.5;
			if (wave > 0.8 + sc_bayer(ap) * 0.15) {
				c.rgb *= vec3(1.16, 1.1, 1.2);
			}
		}
		c.rgb *= deco_tint;
		if (sc_cloud(w, t) > sc_bayer(ap + ivec2(2, 1))) {
			c.rgb *= vec3(0.82, 0.86, 0.95);
		}
	} else if (cell_i == glow_cell) {
		float pulse = 0.5 + 0.5 * sin(t * 1.7 + ph);
		c.rgb *= 1.0 + 0.55 * pulse * step(0.6, c.g); // só os chapéus claros acendem
	} else {
		c.rgb *= deco_tint;
		if (sc_cloud(w, t) > sc_bayer(ivec2(floor(w / SC_PX)) + ivec2(2, 1))) {
			c.rgb *= vec3(0.82, 0.86, 0.95);
		}
	}
	if (f_depth && cell_i != glow_cell) {
		c.rgb *= mix(vec3(1.0), LONG_SHADE, smoothstep(0.15, 0.85, shaded + (sc_bayer(ivec2(floor(w / SC_PX))) - 0.5) * 0.3));
	}
	COLOR = c * tint;
}
