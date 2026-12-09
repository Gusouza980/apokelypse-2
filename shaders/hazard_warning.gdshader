shader_type canvas_item;

// Aviso no chão dos ataques dos inimigos (plano horda-variada, T2 e T3; web: js/systems/hazards.js draw).
// INSTANCE_CUSTOM = (valor, modo, largura px, altura px) do quad. O quad vai de (0, 0) a (1, 1) e a cor da
// instância é a do tipo do atacante.
//   modo 0, zona enchendo: elipse com disco interno até `valor`, borda tracejada que pisca no último quarto.
//   modo 1, zona detonada: anel que abre (valor = 0 a 1) e some.
//   modo 2, faixa enchendo: retângulo com miolo até `valor` na largura e borda tracejada.
//   modo 3, faixa detonada: clarão que esmaece com um miolo branco.
const float TAU_ = 6.28318530718;

// INSTANCE_CUSTOM só existe no vertex(): chega ao fragment por um varying sem interpolação.
varying flat vec4 v_data;

void vertex() {
	v_data = INSTANCE_CUSTOM;
}

void fragment() {
	float value = v_data.x;
	int mode = int(v_data.y + 0.5);
	vec2 px = v_data.zw;
	float blink = step(0.5, fract(TIME / 0.12));
	vec3 col = COLOR.rgb;
	float a = 0.0;
	if (mode < 2) {
		vec2 p = UV * 2.0 - 1.0;
		float d = length(p);
		float half_w = px.x * 0.5;
		if (mode == 0) {
			float inside = 1.0 - step(1.0, d);
			a = inside * 0.16;
			a = max(a, inside * (1.0 - step(value, d)) * 0.32);
			float ang = atan(p.y, p.x);
			float dash = step(fract(ang / TAU_ * 14.0), 0.5);
			float edge = step(1.0 - 2.0 / half_w, d) * inside * dash;
			a = max(a, edge * ((value > 0.75 && blink > 0.5) ? 0.95 : 0.6));
		} else {
			float r = mix(4.0 / half_w, 1.0, value);
			float w = 5.0 / half_w;
			a = (1.0 - smoothstep(w * 0.4, w, abs(d - r))) * (1.0 - value);
		}
	} else {
		float across = abs(UV.y * 2.0 - 1.0);
		if (mode == 2) {
			a = across < value ? 0.34 : 0.14;
			vec2 q = UV * px;
			float bx = step(q.x, 2.0) + step(px.x - 2.0, q.x);
			float by = step(q.y, 2.0) + step(px.y - 2.0, q.y);
			float dash_x = step(fract(q.x / 12.0), 0.5);
			float dash_y = step(fract(q.y / 12.0), 0.5);
			float edge = max(by * dash_x, bx * dash_y);
			a = max(a, edge * ((value > 0.75 && blink > 0.5) ? 0.95 : 0.6));
		} else {
			a = 0.7 * (1.0 - value);
			float core = 1.0 - step(0.4, across);
			col = mix(col, vec3(1.0), core * 0.9);
			a = max(a, core * 0.9 * (1.0 - value));
		}
	}
	COLOR = vec4(col, a);
}
