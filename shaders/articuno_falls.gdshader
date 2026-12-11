shader_type canvas_item;

// A face da cachoeira congelada (roteiro "Articuno — O Gelo que Respira", plano
// docs/plans/2026-12-11-articuno-pixel-art.md). Desenha o quadro de falls.png como está (texels opacos ou
// vazados, nunca alfa parcial) e, por cima, só troca cores da paleta em degraus:
// - `glow` (0–3): o contorno de fora acende um degrau por batida do coração;
// - `answer` (0–4): a resposta ao gelo que canta, um brilho que sobe pela face em 4 faixas;
// - `tint`: a luz da cena (em degraus, dada pelo script).
// GL Compatibility.

uniform vec4 frame_rect = vec4(0.0, 0.0, 0.2, 1.0); // UV do quadro na folha (x, y, w, h)
uniform int glow = 0;
uniform int answer = 0;
uniform vec3 tint = vec3(1.0);
uniform vec4 c_ice2 : source_color = vec4(0.435, 0.663, 0.800, 1.0);    // #6fa9cc
uniform vec4 c_frost1 : source_color = vec4(0.659, 0.824, 0.910, 1.0);  // #a8d2e8
uniform vec4 c_light_a : source_color = vec4(0.949, 0.984, 1.0, 1.0);   // #f2fbff
uniform vec4 c_light_b : source_color = vec4(0.624, 0.953, 1.0, 1.0);   // #9ff3ff

// 1 dentro do quadro da folha, 0 fora (o vizinho de fora do quadro conta como vazado)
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
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 texel = floor(UV / px);
	vec3 col = c.rgb * tint;
	bool odd = mod(texel.x + texel.y, 2.0) > 0.5;
	if (glow > 0) {
		// contorno de fora: o vizinho e o vizinho do vizinho vazados (os furos da retícula não contam)
		vec2 u1 = vec2(px.x, 0.0);
		vec2 u2 = vec2(px.x * 2.0, 0.0);
		float l = max(texture(TEXTURE, UV - u1).a * in_frame(UV - u1), texture(TEXTURE, UV - u2).a * in_frame(UV - u2));
		float r = max(texture(TEXTURE, UV + u1).a * in_frame(UV + u1), texture(TEXTURE, UV + u2).a * in_frame(UV + u2));
		if (l < 0.5 || r < 0.5) {
			col = glow == 1 ? c_ice2.rgb : (glow == 2 ? c_frost1.rgb : c_light_b.rgb);
		}
	}
	if (answer > 0) {
		float row = (UV.y - frame_rect.y) / frame_rect.w; // 0 em cima, 1 no pé
		float band_ = floor((1.0 - row) * 4.0) + 1.0;     // 1 no pé … 4 no alto
		if (abs(band_ - float(answer)) < 0.5) {
			col = odd ? c_light_a.rgb : c_frost1.rgb;
		}
	}
	COLOR = vec4(col, 1.0);
}
