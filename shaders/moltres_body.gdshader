shader_type canvas_item;

// O sprite real do Moltres (assets/pokemon/146) e o seu surgimento dentro da erupção (plano
// 2026-12-04-moltres-ultima-volta-da-chama, revisão pixel art). O quadro da folha é a máscara: nada de
// anatomia desenhada, só a cor e a visibilidade dos texels do próprio quadro mudam. Tudo é decidido por
// texel, com cores chapadas da paleta do fogo (fire_pixel.gdshaderinc) e 12 poses por segundo:
// - reveal: a silhueta aparece de dentro para fora, por ruído que corre (ora se distingue, ora some
//   entre as línguas de fogo); a borda do que aparece fica em brasa;
// - sil: 1 = silhueta escura e incandescente, 0 = as cores do sprite (a troca é por texel, em
//   pontilhado, no mesmo quadro e na mesma posição);
// - crest: o alto do corpo (penacho e olhos) acende antes do resto;
// - cracks: rachaduras de brasa de 1 texel que se espalham do peito;
// - burn: a silhueta vira chama (texels da paleta do fogo); heat: calor nas cores, em degraus;
// - white: o quadro branco que esconde a troca de pose na batida de asas.
// GL Compatibility.

#include "res://shaders/fire_pixel.gdshaderinc"

uniform vec4 frame_rect = vec4(0.0, 0.0, 1.0, 1.0); // quadro atual no atlas (uv x, y, largura, altura)
uniform float reveal = 1.0;
uniform float sil = 0.0;
uniform float crest = 0.0;
uniform float cracks = 0.0;
uniform float burn = 0.0;
uniform float heat = 0.0;
uniform float white = 0.0;

const vec3 CORE0 = vec3(0.11, 0.03, 0.03);
const vec3 CORE1 = vec3(0.27, 0.07, 0.03);

void vertex() {
	fp_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// 1 dentro do quadro da folha, 0 fora (o vizinho de fora do quadro conta como vazio)
float in_frame(vec2 uv) {
	vec2 lo = frame_rect.xy;
	vec2 hi = frame_rect.xy + frame_rect.zw;
	return (uv.x < lo.x || uv.y < lo.y || uv.x > hi.x || uv.y > hi.y) ? 0.0 : 1.0;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.5) {
		discard;
	}
	vec2 tp = TEXTURE_PIXEL_SIZE;
	vec2 texel = floor(UV / tp);
	vec2 local = ((texel + 0.5) * tp - frame_rect.xy) / frame_rect.zw; // 0..1 dentro do quadro
	float tm = fp_time(TIME);
	float bay = fp_bayer(texel);
	float n = fire_fbm(texel * 0.09 + vec2(0.0, tm * 2.6));
	float fl = fire_noise(texel * 0.05 + vec2(tm * 1.3, -tm * 2.1));
	// de dentro para fora, com o alto (penacho, olhos) adiantado
	float d = length((local - vec2(0.5, 0.52)) * vec2(1.0, 1.25)) * 1.7;
	float top = 1.0 - smoothstep(0.18, 0.42, local.y);
	float k = reveal * 1.5 - d * 0.55 + top * crest * 0.5 + (fl - 0.5) * 0.45 * (1.0 - reveal);
	bool rim = false;
	if (reveal < 0.999) {
		if (k < n) {
			discard;
		}
		rim = k < n + 0.1;
	}
	vec2 ux = vec2(tp.x, 0.0);
	vec2 uy = vec2(0.0, tp.y);
	float around = texture(TEXTURE, UV + ux).a * in_frame(UV + ux);
	around = min(around, texture(TEXTURE, UV - ux).a * in_frame(UV - ux));
	around = min(around, texture(TEXTURE, UV + uy).a * in_frame(UV + uy));
	around = min(around, texture(TEXTURE, UV - uy).a * in_frame(UV - uy));
	bool edge = around < 0.5;
	float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	vec3 col = c.rgb;
	if (sil > bay) {
		// silhueta: miolo escuro de brasa em 2 tons, contorno incandescente, o alto aceso por `crest`
		col = lum > 0.5 ? CORE1 : CORE0;
		if (edge) {
			col = n > 0.5 ? FP_YEL : FP_ORG;
		} else if (top * crest * smoothstep(0.45, 0.8, lum) > 0.35 + bay * 0.3) {
			col = FP_YEL;
		}
		// rachaduras de brasa: veios de 1 texel que nascem no peito e se espalham
		float vein = abs(fire_noise(texel * 0.19 + vec2(3.0, 1.0)) - 0.5);
		if (cracks > 0.01 && vein < 0.035 && d < cracks * 1.25) {
			col = vein < 0.012 ? FP_YEL : FP_ORG;
		}
	}
	// o que acabou de aparecer arde por um instante
	if (rim) {
		col = sil > 0.5 ? FP_YEL : FP_PALE;
	}
	if (burn > bay) {
		col = fp_tone(clamp(0.4 + 0.5 * n + 0.3 * lum, 0.0, 1.0), false);
	}
	col += vec3(1.0, 0.55, 0.18) * floor(clamp(heat, 0.0, 1.0) * 4.0 + 0.5) / 4.0 * 0.35;
	if (white > 0.5) {
		col = FP_PALE;
	}
	COLOR = vec4(col, 1.0);
}
