shader_type canvas_item;

// Efeitos de raridade das cartas TCG (plano 2026-12-09-album-tcg), 100% compatível com GL Compatibility.
// Preserva a legibilidade da arte e dos textos enquanto diferencia os 6 tiers e anima o clarão de revelação.
// Todas as células de brilho e cintila encaixam na grade pixelada `pixel_grid`.

uniform int tier = 0; // 0=common, 1=uncommon, 2=rare, 3=holo, 4=ultra, 5=secret
uniform vec2 tilt = vec2(0.0, 0.0); // -1.0..1.0
uniform float time_sec = 0.0;
uniform float reveal : hint_range(0.0, 1.0) = 0.0;
uniform float pixel_grid = 64.0;

varying vec4 v_mod;

void vertex() {
	v_mod = COLOR;
}

float tcg_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 tcg_hue(float h) {
	return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

// Estrela pixelada em cruz 3x3 dentro da grade de células.
float tcg_cross_star(vec2 cell, float time_v, vec2 tilt_v, float density, float speed) {
	vec2 block = floor(cell / 3.0);
	vec2 local_c = cell - 3.0 * block;
	float h = tcg_hash(block + vec2(11.3, 5.7));
	if (h < density) {
		return 0.0;
	}
	vec2 d = abs(local_c - vec2(1.0));
	float shape = 0.0;
	if (d.x + d.y < 0.5) {
		shape = 1.0; // centro branco brilhante
	} else if (d.x + d.y < 1.5) {
		shape = 0.52; // braços da cruz
	}
	float phase = h * 53.0 + tilt_v.x * 2.6 + tilt_v.y * 1.9;
	float tw = pow(max(0.0, sin(time_v * speed + phase)), 8.0);
	return shape * tw;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec3 col = c.rgb;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));

	float gx = max(pixel_grid, 8.0);
	vec2 grid = vec2(gx, floor(gx * 1.38));
	vec2 cell = floor(UV * grid);
	vec2 q_uv = (cell + vec2(0.5)) / grid;

	vec2 d_edge = abs(q_uv - vec2(0.5)) * 2.0;
	float edge = max(d_edge.x, d_edge.y);
	float vig = smoothstep(0.66, 1.04, edge);

	if (tier == 0) {
		// Comum: arte limpa, vinheta sutil de papel fosco nas bordas.
		col *= mix(1.0, 0.90, vig);
	} else if (tier == 1) {
		// Incomum: brilho prata-menta sutil nas bordas que reage à inclinação.
		col *= mix(1.0, 0.93, vig);
		vec2 dir = tilt + vec2(0.35, -0.25);
		float tilt_dot = dot(q_uv - vec2(0.5), dir);
		float sheen = smoothstep(0.66, 0.98, edge) * clamp(0.42 + tilt_dot * 0.9 + 0.12 * sin(time_sec * 1.2), 0.0, 1.0);
		col += vec3(0.16, 0.24, 0.22) * sheen * (0.55 + 0.45 * luma);
	} else if (tier == 2) {
		// Rara: faixa diagonal prateada deslizante + acento brilhante na borda.
		float diag = q_uv.x * 0.78 + q_uv.y * 0.54;
		float glide = fract(time_sec * 0.20) * 2.4 - 0.7;
		float shifted = diag - (tilt.x * 0.24 + tilt.y * 0.16);
		float band = exp(-pow((shifted - glide) * 7.5, 2.0));
		float tilt_glint = exp(-pow((diag - (0.66 + tilt.x * 0.32 + tilt.y * 0.20)) * 3.8, 2.0));
		float rim = step(0.91, edge) * (1.0 - step(0.985, edge));
		col += vec3(0.76, 0.88, 1.0) * (band * 0.30 + tilt_glint * 0.16) * (0.45 + 0.55 * luma);
		col += vec3(0.36, 0.68, 0.98) * rim * (0.28 + 0.12 * sin(time_sec * 2.2));
	} else if (tier == 3) {
		// Holo: faixa holográfica iridescente + células pixeladas cintilantes que reagem ao tilt.
		float diag = q_uv.x * 0.80 + q_uv.y * 0.60;
		float center = 0.70 + tilt.x * 0.36 + tilt.y * 0.22 + sin(time_sec * 0.9) * 0.14;
		float holo_band = exp(-pow((diag - center) * 3.6, 2.0));
		vec3 holo_rgb = tcg_hue(diag * 1.65 + tilt.x * 0.48 - tilt.y * 0.28 - time_sec * 0.18);

		float h = tcg_hash(cell);
		float cell_wave = sin(h * 21.0 + tilt.x * 4.0 + tilt.y * 3.0 + time_sec * 1.8);
		float glitter = step(0.76, h) * smoothstep(0.62, 0.98, cell_wave);
		float tw = pow(max(0.0, sin(time_sec * 3.6 + h * 47.0 + tilt.x * 2.4)), 10.0) * step(0.91, h);
		float star = tcg_cross_star(cell, time_sec, tilt, 0.93, 3.5);

		float rim = smoothstep(0.88, 0.97, edge);
		col += holo_rgb * (0.10 + 0.32 * holo_band) * (0.45 + 0.55 * luma);
		col += mix(holo_rgb, vec3(1.0), 0.55) * (glitter * 0.24 + tw * 0.55 + star * 0.75);
		col += holo_rgb * rim * 0.22;
	} else if (tier == 4) {
		// Ultra Rara: trama cruzada prismática na grade de pixels + brilho arco-íris vivo + faíscas coloridas.
		float w1 = sin((cell.x + cell.y) * 0.70 + tilt.x * 3.2);
		float w2 = sin((cell.x - cell.y) * 0.70 - tilt.y * 3.2);
		float hatch = smoothstep(0.55, 0.95, 0.5 + 0.5 * (w1 * w2));

		float d1 = q_uv.x * 0.75 + q_uv.y * 0.65;
		float d2 = q_uv.x * 0.65 - q_uv.y * 0.75;
		float s1 = exp(-pow((d1 - (0.70 + tilt.x * 0.42 + sin(time_sec * 1.1) * 0.16)) * 3.1, 2.0));
		float s2 = exp(-pow((d2 - (tilt.y * 0.36 + cos(time_sec * 0.85) * 0.14)) * 3.6, 2.0));
		vec3 prism = tcg_hue(d1 * 1.9 + d2 * 0.75 + tilt.x * 0.55 + tilt.y * 0.40 - time_sec * 0.25);

		float h = tcg_hash(cell + vec2(3.1, 7.7));
		float spark = step(0.86, h) * pow(max(0.0, sin(time_sec * 4.2 + h * 53.0 + (tilt.x + tilt.y) * 3.0)), 8.0);
		vec3 spark_col = mix(tcg_hue(h * 7.3 + time_sec * 0.32), vec3(1.0), 0.45);
		float star = tcg_cross_star(cell, time_sec, tilt, 0.89, 4.0);

		float rim = smoothstep(0.87, 0.97, edge);
		col = mix(col, col * (0.94 + 0.16 * prism), 0.42);
		col += prism * (0.11 + 0.28 * s1 + 0.18 * s2 + 0.16 * hatch) * (0.45 + 0.55 * luma);
		col += spark_col * spark * 0.65 + mix(prism, vec3(1.0), 0.65) * star * 0.85;
		col += prism * rim * 0.30;
	} else {
		// Secreta (Hyper Rare): Gold Hyper Foil dourado intenso, ondas diagonais, aura na borda e estrelas brancas/ouro.
		col = mix(col, col * vec3(1.10, 0.97, 0.74) + vec3(0.14, 0.10, 0.02) * luma, 0.42);

		float diag = q_uv.x * 0.82 + q_uv.y * 0.58;
		float wave = 0.5 + 0.5 * sin(diag * 14.0 - time_sec * 2.8 + tilt.x * 4.6 + tilt.y * 3.2);
		float sweep = exp(-pow((diag - (0.70 + tilt.x * 0.38 + sin(time_sec * 1.2) * 0.22)) * 3.3, 2.0));
		float etch = step(0.55, sin((cell.x + cell.y) * 0.85 + tilt.x * 2.5) * sin((cell.x - cell.y) * 0.85 - tilt.y * 2.5));

		vec3 gold_warm = vec3(1.0, 0.74, 0.18);
		vec3 gold_pale = vec3(1.0, 0.97, 0.72);
		vec3 gold_tone = mix(gold_warm, gold_pale, wave * 0.55 + sweep * 0.45);
		col += gold_tone * (0.14 + 0.28 * sweep + 0.12 * wave + 0.08 * etch) * (0.45 + 0.55 * luma);

		// Aura pulsante na borda dourada.
		float pulse = 0.68 + 0.32 * sin(time_sec * 3.8);
		float rim_flow = 0.5 + 0.5 * sin((q_uv.x + q_uv.y) * 6.0 - time_sec * 3.2);
		float gold_border = smoothstep(0.84, 0.95, edge);
		float crisp_rim = step(0.93, edge);
		col += mix(gold_warm, gold_pale, rim_flow) * (gold_border * 0.38 * pulse + crisp_rim * 0.42);

		// Estrelas pixeladas ouro/branco de alto contraste.
		float star = tcg_cross_star(cell, time_sec, tilt, 0.84, 4.4);
		float h = tcg_hash(cell + vec2(19.0, 2.0));
		float micro = step(0.91, h) * pow(max(0.0, sin(time_sec * 4.8 + h * 61.0 + tilt.x * 3.0)), 8.0);
		col += mix(gold_warm, vec3(1.0, 1.0, 0.96), clamp(star * 1.15, 0.0, 1.0)) * star * 0.95;
		col += gold_pale * micro * 0.65;
	}

	if (reveal > 0.001) {
		vec3 flash = mix(vec3(1.0, 0.88, 0.42), vec3(1.0, 1.0, 0.97), reveal);
		col = mix(col, flash, reveal * 0.88) + flash * (reveal * 0.35);
	}

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.5)), c.a) * v_mod;
}
