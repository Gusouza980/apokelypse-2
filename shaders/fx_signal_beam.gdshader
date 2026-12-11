shader_type canvas_item;
render_mode blend_mix, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Raio Sinal (Inseto; plano 2026-12-04-ataques-erros-e-evolucao, T3). Um retângulo por raio ligado, desenhado
// pelo AreaSystem num item de canvas próprio cuja transformação leva o quad unitário (x 0..1 de
// 0,6 × largura atrás da boca até a ponta, y −0,5..0,5) para o mundo: comprimento em x, altura (2,2 × largura do golpe) em y.
// COLOR.r = abertura (0..1 nos primeiros 0,1 s), COLOR.g = fim (1..0 nos últimos 0,15 s), COLOR.b = 1 evoluído
// (plano golpes-inseto, T4: miolo mais grosso, três fitas, halo tracejado e mais brilhos; a largura já vem da regra).
// Desenho: miolo branco-amarelado, corpo verde-limão com contorno escuro, pulsos de sinal que
// correm para fora (o corpo engorda e clareia), duas fitas que se trançam em volta, brilho na boca
// e ponta arredondada. Células de 2 px nos eixos do mundo.

#include "res://shaders/forms_common.gdshaderinc"

varying vec2 size_px;
varying vec2 axis;
varying vec3 params;

void vertex() {
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy));
	axis = normalize(MODEL_MATRIX[0].xy);
	params = COLOR.rgb;
}

void fragment() {
	// Origem na boca (x = 0); q em px nos eixos do raio, preso à célula de 2 px do mundo.
	vec2 q = vec2(UV.x * size_px.x, (UV.y - 0.5) * size_px.y);
	vec2 w = vec2(q.x * axis.x - q.y * axis.y, q.x * axis.y + q.y * axis.x);
	vec2 cell = floor(w / FM_PX);
	w = (cell + 0.5) * FM_PX;
	q = vec2(w.x * axis.x + w.y * axis.y, -w.x * axis.y + w.y * axis.x);
	float t = TIME;
	float open = params.x;
	float fade = params.y;
	bool evo = params.z > 0.5;
	float W = size_px.y / 2.2; // largura do golpe
	float pad = W * 0.6; // o quad começa um pouco atrás da boca, para o brilho caber
	q.x -= pad;
	float len = (size_px.x - pad) * (1.0 - (1.0 - open) * (1.0 - open));
	float x = q.x;
	float y = abs(q.y);
	int rank = -1;
	// Pulso de sinal: faixas que correm da boca para a ponta.
	float ph = fract(x / 46.0 - t * 3.2);
	float pulse = ph < 0.16 ? 1.0 - ph / 0.16 : 0.0;
	float body = W * 0.5 * fade * (0.88 + 0.12 * sin(x * 0.17 - t * 34.0)) * (1.0 + 0.35 * pulse);
	float core = W * (evo ? 0.27 : 0.2) * fade * (1.0 + 0.4 * pulse);
	float d = y;
	if (x > len - body) {
		// Ponta arredondada.
		d = length(vec2(x - (len - body), q.y));
	}
	if (x >= 0.0 && x <= len + 1.0) {
		if (d < core) rank = 25;
		else if (d < body * 0.62) rank = pulse > 0.3 ? 25 : 24;
		else if (d < body - 1.6) rank = (pulse > 0.3 || fm_bayer(cell) < 0.3) ? 23 : 22;
		else if (d < body + 0.4) rank = 21;
		else if (d < body + 2.0) rank = 20;
		// Duas fitas trançadas em volta do corpo.
		if (x < len - 4.0) {
			for (int s = 0; s < 3; s++) {
				if (s == 2 && !evo) break;
				float sg = s == 1 ? -1.0 : 1.0;
				float ph = x * 0.085 - t * 20.0 + (s == 2 ? 2.094 : 0.0);
				float yy = sg * sin(ph) * W * (s == 2 ? 0.8 : 0.62) * fade;
				float front = sg * cos(ph);
				if (abs(q.y - yy) < 1.2 && (front > 0.0 || d > body + 0.5)) rank = front > 0.0 ? 24 : 22;
			}
		}
		// Brilhos soltos que acompanham o raio.
		if (d > body + 2.0 && d < W * 1.05 && fm_hash(cell.x, cell.y, floor(t * 18.0)) > (evo ? 0.965 : 0.985)) rank = 24;
		// Evoluído: halo tracejado que corre em volta do corpo.
		if (evo && d > body + 2.5 && d < body + 4.0 && fract(x / 14.0 - t * 4.0) < 0.5 && x < len - 4.0) rank = 23;
	}
	// Brilho na boca.
	float mouth = length(q) - W * 0.55 * fade * (1.0 + 0.2 * sin(t * 40.0));
	if (mouth < 0.0) rank = mouth < -W * 0.25 ? 25 : 24;
	if (rank < 0 || fade <= 0.0) discard;
	COLOR = vec4(fm_col(rank), 1.0);
	COLOR.a *= attack_alpha;
}
