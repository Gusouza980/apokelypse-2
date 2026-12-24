shader_type canvas_item;

// Quadro de uma folha SpriteCollab dentro do atlas da horda (plano horda-em-lote, T6).
// O quad vai de (0, 0) a (1, 1); o transform da instância já escala para w×h×ART e põe o canto
// no lugar certo. INSTANCE_CUSTOM = (esquerda, topo, largura, altura) do quadro no atlas, em px.
// A cor da instância leva o flash de dano em g e b; r leva o Y dos pés do inimigo (mundo), para o
// teste de profundidade com as árvores; o alfa leva os sinais (1 - 0,25 × reforçado - 0,5 × escudo).
// Compatível com GL Compatibility.
//
// Sinais por instância (plano 2026-12-03-melhorias-visuais-da-run, item 1):
// - reforçado: contorno dourado de 1 px de arte em volta do corpo;
// - escudo (escudeiro da horda): aura azul-ciano que segue a silhueta (1 a 2 px de arte), pulsando, e
//   um brilho que corre pelo corpo. Com os dois, o dourado fica colado no corpo e o ciano por fora.
// As leituras extras do atlas só acontecem nessas instâncias (poucas na tela).
//
// Profundidade com as árvores (plano 2026-11-29-visual-cenario, seção 8): a horda inteira é um só
// MultiMesh acima das árvores. tree_depth guarda, por pixel de arte, a linha de tile do pé da árvore mais à
// frente que cobre aquele pixel (0 = nenhuma). Se o pé dessa árvore está abaixo do pé do inimigo, a árvore
// está na frente: o pixel do inimigo some e a copa aparece. Mapa infinito (plano 2026-12-08-mapa-infinito): a
// textura é uma janela toroidal em volta da câmera (pixel de arte mod tamanho) e guarda ty mod depth_wrap + 1;
// o ty do pé é o valor com esse resto mais perto da linha do próprio pixel (a copa fica a poucos tiles do pé).
//
// No fragment(), o COLOR de entrada já vem multiplicado por texture(TEXTURE, UV), que aqui seria o
// atlas inteiro. Por isso a cor da instância passa por `tint`, lida no vertex().

uniform sampler2D atk_atlas_0 : filter_nearest, repeat_disable;
uniform sampler2D atk_atlas_1 : filter_nearest, repeat_disable;
uniform sampler2D atk_atlas_2 : filter_nearest, repeat_disable;
uniform sampler2D tree_depth : filter_nearest, repeat_disable;
#include "res://shaders/relief_depth.gdshaderinc"
uniform bool relief_mode = false;
uniform bool depth_on = false;
uniform float tile_px = 32.0;
uniform float foot_y = 28.0; // pé da árvore dentro do tile (ClearingMap.TREE_FOOT_Y)
uniform float depth_wrap = 254.0; // ClearingMap.DEPTH_WRAP
uniform vec3 veil = vec3(0.0, 0.0, -1.0); // árvores escondidas pela fenda: centro e raio
// Névoa do clima (plano 2026-12-08-clima-no-mapa; WeatherMap): centro (o jogador, mundo) e força 0..1; raio perto,
// raio longe (px de mundo) e alfa mínimo. Longe do jogador o inimigo comum vira vulto cinza pontilhado.
uniform vec3 wx_fog = vec3(0.0);
uniform vec3 wx_fog_r = vec3(210.0, 380.0, 0.1);
// Fantasmas da Torre Pokémon (plano 2026-12-09-kanto, K6; SiteTheme.phantom_near/far): xy = jogador (mundo), z = raio em que
// o Fantasma aparece inteiro, w = raio além do qual some (0 = desligado). Entre os dois, o corpo se desfaz em pixels
// (pontilhado Bayer) e puxa para o violeta pálido. Só nas instâncias marcadas (sinal de 1/8 no alfa).
uniform vec4 phantom = vec4(0.0);

#include "res://shaders/mega_dither.gdshaderinc"

// Vizinhos lidos pelo contorno e pela aura: 4 em cruz (1 px de arte), 4 diagonais e 4 a 2 px em cruz.
const vec2 AURA_STEPS[12] = {
	vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0),
	vec2(1.0, 1.0), vec2(-1.0, 1.0), vec2(1.0, -1.0), vec2(-1.0, -1.0),
	vec2(2.0, 0.0), vec2(-2.0, 0.0), vec2(0.0, 2.0), vec2(0.0, -2.0)
};

varying vec4 frame_px;
varying flat float atlas_page;
varying vec4 tint;
varying flat float packed_outline; // 1 = reforçado (plano horda-variada, T5): contorno dourado em volta do corpo
varying flat float shield_aura; // 1 = com escudo: aura ciano em volta do corpo
varying flat float phantom_on; // 1 = Fantasma que só aparece perto (Torre Pokémon)
varying vec2 wpos;
varying float feet;
varying flat float above;
varying flat float brush; // 1 = pisando no capinzal da Safari (canal G do campo de profundidade)

void vertex() {
	atlas_page = floor(INSTANCE_CUSTOM.y / 8192.0);
	frame_px = vec4(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y - atlas_page * 8192.0, INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.w);
	feet = COLOR.r;
	// O alfa da instância leva os sinais (HordeRender._fill); a cor do quadro sempre sai opaca.
	// Oitavos: 1 = fantasma, 2 = reforçado, 4 = escudo (HordeRender.SIGN_*).
	float encoded = floor((1.0 - COLOR.a) * 16.0 + 0.5);
	above = mod(encoded, 2.0);
	float signs = floor(encoded * 0.5);
	phantom_on = mod(signs, 2.0) >= 1.0 ? 1.0 : 0.0;
	packed_outline = mod(floor(signs / 2.0), 2.0) >= 1.0 ? 1.0 : 0.0;
	shield_aura = signs >= 4.0 ? 1.0 : 0.0;
	tint = vec4(1.0, COLOR.g, COLOR.b, 1.0);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	brush = 0.0;
	if (relief_mode) {
		ivec2 size = textureSize(tree_depth, 0);
		vec2 foot = floor(vec2((MODEL_MATRIX * vec4(0.5, 1.0, 0.0, 1.0)).x, feet) * 0.5);
		float g = 0.0;
		for (int k = -1; k <= 1; k++) {
			g = max(g, texelFetch(tree_depth, ivec2(mod(foot + vec2(float(k) * 5.0, -3.0), vec2(size))), 0).g);
		}
		brush = step(0.5, g);
	}
}

void fragment() {
	vec2 px = frame_px.xy + UV * frame_px.zw;
	vec2 tex_size = atlas_page < 0.5 ? vec2(textureSize(TEXTURE, 0)) : (atlas_page < 1.5 ? vec2(textureSize(atk_atlas_0, 0)) : (atlas_page < 2.5 ? vec2(textureSize(atk_atlas_1, 0)) : vec2(textureSize(atk_atlas_2, 0))));
	vec2 uv0 = px / tex_size;
	vec4 c = (atlas_page < 0.5 ? texture(TEXTURE, uv0) : (atlas_page < 1.5 ? texture(atk_atlas_0, uv0) : (atlas_page < 2.5 ? texture(atk_atlas_1, uv0) : texture(atk_atlas_2, uv0)))) * tint;
	if (packed_outline > 0.5 || shield_aura > 0.5) {
		vec2 lo = frame_px.xy;
		vec2 hi = frame_px.xy + frame_px.zw;
		vec2 cell = floor(px) + 0.5;
		if (c.a < 0.1) {
			// Pixel vazio: distância (em px de arte, até 2) ao pixel do corpo mais próximo, dentro do mesmo quadro.
			float near1 = 0.0; // vizinho em cruz (1 px)
			float near2 = 0.0; // diagonal ou a 2 px em cruz
			for (int k = 0; k < 12; k++) {
				vec2 d = AURA_STEPS[k];
				if (k >= 4 && shield_aura < 0.5) {
					break; // só o contorno dourado: 4 leituras, como antes
				}
				vec2 q = cell + d;
				if (q.x >= lo.x && q.y >= lo.y && q.x < hi.x && q.y < hi.y) {
					vec2 uq = q / tex_size;
					float a = (atlas_page < 0.5 ? texture(TEXTURE, uq) : (atlas_page < 1.5 ? texture(atk_atlas_0, uq) : (atlas_page < 2.5 ? texture(atk_atlas_1, uq) : texture(atk_atlas_2, uq)))).a;
					if (k < 4) {
						near1 = max(near1, a);
					} else {
						near2 = max(near2, a);
					}
				}
			}
			if (shield_aura > 0.5) {
				// Pulso de 0,9 s, com fase pela posição para a horda não piscar em uníssono.
				float pulse = 0.5 + 0.5 * sin(TIME * 7.0 + feet * 0.11 + wpos.x * 0.05);
				vec3 inner = vec3(0.42, 0.93, 1.0);
				vec3 outer = vec3(0.22, 0.58, 1.0);
				if (packed_outline > 0.5) {
					// Reforçado e com escudo: dourado colado no corpo, ciano por fora.
					if (near1 > 0.5) {
						c = vec4(1.0, 0.82, 0.25, 1.0);
					} else if (near2 > 0.5) {
						c = vec4(inner, 0.8 + 0.2 * pulse);
					}
				} else if (near1 > 0.5) {
					c = vec4(inner, 0.85 + 0.15 * pulse);
				} else if (near2 > 0.5) {
					c = vec4(outer, 0.4 + 0.4 * pulse);
				}
			} else if (near1 > 0.5) {
				c = vec4(1.0, 0.82, 0.25, 1.0);
			}
		} else if (shield_aura > 0.5) {
			// Corpo com escudo: um tom frio leve e uma faixa de brilho que desce na diagonal.
			vec2 f = cell - frame_px.xy;
			float band = fract((f.x + f.y) * 0.045 - TIME * 0.9);
			float sheen = band < 0.07 ? 0.55 : 0.0;
			c.rgb = mix(c.rgb, vec3(0.55, 0.85, 1.0), 0.16 + sheen);
		}
	}
	if (brush > 0.5) {
		// Mata alta da Safari: o capim é escuro e o corpo pequeno sumia nele. O corpo clareia e o pixel vazio encostado nele
		// vira um fio claro (4 leituras, só no quadro de quem está no capim e só fora do corpo).
		if (c.a > 0.1) {
			c.rgb = min(c.rgb * 1.28 + 0.05, vec3(1.0));
		} else {
			vec2 cell = floor(px) + 0.5;
			float near = 0.0;
			for (int k = 0; k < 4; k++) {
				vec2 q = cell + AURA_STEPS[k];
				if (q.x >= frame_px.x && q.y >= frame_px.y && q.x < frame_px.x + frame_px.z && q.y < frame_px.y + frame_px.w) {
					vec2 uq = q / tex_size;
					near = max(near, (atlas_page < 0.5 ? texture(TEXTURE, uq) : (atlas_page < 1.5 ? texture(atk_atlas_0, uq) : (atlas_page < 2.5 ? texture(atk_atlas_1, uq) : texture(atk_atlas_2, uq)))).a);
				}
			}
			if (near > 0.5) {
				c = vec4(0.86, 0.90, 0.72, 0.7);
			}
		}
	}
	if (relief_mode && c.a > 0.0) {
		if (above < 0.5) c.a *= 1.0 - relief_cover(tree_depth, wpos, feet);
	} else if (depth_on && c.a > 0.0) {
		vec2 ap = floor(wpos / 2.0);
		vec2 size = vec2(textureSize(tree_depth, 0));
		float row = floor(texelFetch(tree_depth, ivec2(ap - size * floor(ap / size)), 0).r * 255.0 + 0.5);
		if (row > 0.0) {
			float here = floor(wpos.y / tile_px);
			float d = mod(row - 1.0 - here, depth_wrap);
			if (d > depth_wrap * 0.5) {
				d -= depth_wrap;
			}
			float tree_feet = (here + d) * tile_px + foot_y;
			bool hidden_tree = veil.z > 0.0 && distance(wpos, veil.xy) <= veil.z;
			if (tree_feet > feet && !hidden_tree) {
				c.a = 0.0;
			}
		}
	}
	if (wx_fog.z > 0.0 && c.a > 0.0) {
		float far = smoothstep(wx_fog_r.x, wx_fog_r.y, distance(wpos, wx_fog.xy)) * wx_fog.z;
		c.rgb = mix(c.rgb, vec3(0.74, 0.77, 0.84), far * 0.75);
		// Alfa em degraus pontilhados na grade de px de arte: o vulto some em pixel art, sem rampa lisa.
		float keep = mix(1.0, wx_fog_r.z, far);
		c.a *= clamp(floor(keep * 4.0 + mega_bayer4(floor(wpos / 2.0))) / 4.0, wx_fog_r.z, 1.0);
	}
	if (phantom_on > 0.5 && phantom.w > 0.0 && c.a > 0.0) {
		float far = smoothstep(phantom.z, phantom.w, distance(wpos, phantom.xy));
		c.rgb = mix(c.rgb, vec3(0.72, 0.62, 0.95), far * 0.6);
		c.a *= step(mega_bayer4(floor(wpos / 2.0)) * 0.98 + 0.01, 1.0 - far);
	}
	COLOR = c;
}
