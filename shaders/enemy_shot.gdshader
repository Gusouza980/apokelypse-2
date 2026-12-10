shader_type canvas_item;
render_mode unshaded, blend_mix;

// Tiros dos inimigos em pixel art animado por tipo (18 tipos de Journal.types + fallback -1).
// Quad rotacionado na direção do voo (+x = frente, -x = cauda, (0,0) = centro da colisão com
// r_hitbox ≈ 0.45 em p = UV * 2 - 1). INSTANCE_CUSTOM = (age, max_life, type_id, seed).
// Todo projétil tem contorno escuro de 1 célula, núcleo claro centrado em (0,0) e grade 20x20 nítida.
// Compatível estritamente com GL Compatibility (OpenGL 3.3 / GLES3).

const float HALF_GRID = 10.0;
const float CELL_STEP = 0.1;
const float TAU_ES = 6.2831853;

varying vec4 v_custom;
varying vec4 v_tint;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_tint = COLOR;
}

float es_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 es_rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x + s * p.y, -s * p.x + c * p.y);
}

float es_atan(vec2 v) {
	return (abs(v.x) + abs(v.y)) > 0.0001 ? atan(v.y, v.x) : 0.0;
}

vec3 es_outline_col(int tid, vec3 base_col) {
	if (tid == 0) return vec3(0.14, 0.10, 0.08);
	if (tid == 1) return vec3(0.16, 0.03, 0.02);
	if (tid == 2) return vec3(0.04, 0.10, 0.28);
	if (tid == 3) return vec3(0.05, 0.17, 0.04);
	if (tid == 4) return vec3(0.22, 0.13, 0.0);
	if (tid == 5) return vec3(0.05, 0.16, 0.28);
	if (tid == 6) return vec3(0.17, 0.03, 0.02);
	if (tid == 7) return vec3(0.10, 0.03, 0.14);
	if (tid == 8) return vec3(0.15, 0.08, 0.03);
	if (tid == 9) return vec3(0.10, 0.18, 0.36);
	if (tid == 10) return vec3(0.15, 0.03, 0.22);
	if (tid == 11) return vec3(0.09, 0.14, 0.03);
	if (tid == 12) return vec3(0.10, 0.08, 0.06);
	if (tid == 13) return vec3(0.06, 0.04, 0.16);
	if (tid == 14) return vec3(0.06, 0.03, 0.16);
	if (tid == 15) return vec3(0.03, 0.02, 0.06);
	if (tid == 16) return vec3(0.09, 0.11, 0.16);
	if (tid == 17) return vec3(0.24, 0.07, 0.28);
	return clamp(base_col * 0.22, vec3(0.04), vec3(0.18));
}

bool es_body_mask(vec2 q, int tid, float age, float sd) {
	if (abs(q.x) >= 0.98 || abs(q.y) >= 0.98) {
		return false;
	}
	float ph = sd * TAU_ES;
	if (tid == 0) {
		// Normal: estrela/dardo luminoso apontando +x.
		float pulse = 1.0 + 0.06 * sin(age * 16.0 + ph);
		bool arm_x = abs(q.x) * 0.90 + abs(q.y) * 1.95 < 0.52 * pulse && q.x > -0.44;
		bool arm_y = abs(q.y) * 1.15 + abs(q.x) * 1.95 < 0.44 * pulse;
		return arm_x || arm_y || length(q) < 0.28 * pulse;
	}
	if (tid == 1) {
		// Fogo: bola em gota com língua de chama oscilante.
		if (length(q - vec2(0.06, 0.0)) < 0.36) return true;
		if (q.x <= 0.06 && q.x > -0.62) {
			float t = (0.06 - q.x) / 0.68;
			float wob = sin(q.x * 12.0 + age * 22.0 + ph) * 0.12 * t;
			return abs(q.y - wob) < 0.35 * (1.0 - t * 0.82);
		}
		return false;
	}
	if (tid == 2) {
		// Água: jato/gota sinuosa.
		if (length(q - vec2(0.08, 0.0)) < 0.35) return true;
		if (q.x <= 0.08 && q.x > -0.54) {
			float t = (0.08 - q.x) / 0.62;
			float wob = sin(q.x * 13.0 - age * 18.0 + ph) * 0.08 * t;
			return abs(q.y - wob) < 0.34 * (1.0 - t * 0.78);
		}
		return false;
	}
	if (tid == 3) {
		// Planta: folha-navalha girando com núcleo central firme.
		if (length(q) < 0.22) return true;
		vec2 r = es_rot(q, age * 11.0 + ph);
		float flip = 0.62 + 0.38 * abs(cos(age * 7.5 + sd * 3.1416));
		r.y /= flip;
		return abs(r.x) < 0.48 && abs(r.y) < 0.28 * (1.0 - (r.x / 0.48) * (r.x / 0.48)) + 0.03;
	}
	if (tid == 4) {
		// Elétrico: orbe pulsante + cauda em ziguezague a 16 Hz.
		if (length(q) < 0.36 + 0.04 * sin(age * 24.0 + ph)) return true;
		if (q.x <= -0.18 && q.x > -0.72) {
			float frm = floor(age * 16.0 + sd * 13.0);
			float z = (es_hash(vec2(floor(q.x * 5.0), frm)) - 0.5) * 0.30;
			return abs(q.y - z) < 0.10;
		}
		return false;
	}
	if (tid == 5) {
		// Gelo: cristal/lança facetada apontando +x.
		if (q.x >= -0.46 && q.x <= 0.56) {
			float hw = q.x > 0.0 ? 0.33 * (1.0 - q.x / 0.58) : 0.33 * (1.0 + (q.x + 0.04) / 0.56);
			return abs(q.y) < max(hw, 0.06);
		}
		return false;
	}
	if (tid == 6) {
		// Lutador: punho compacto com 3 nós dos dedos e punho.
		bool palm = q.x >= -0.26 && q.x <= 0.26 && abs(q.y) < 0.32;
		float kn = min(length(q - vec2(0.32, -0.25)), min(length(q - vec2(0.34, 0.0)), length(q - vec2(0.32, 0.25))));
		bool cuff = q.x >= -0.44 && q.x <= -0.24 && abs(q.y) < 0.22;
		return palm || kn < 0.095 || cuff;
	}
	if (tid == 7) {
		// Veneno: esfera tóxica borbulhando.
		vec2 e = vec2((q.x - 0.02) / 1.12, q.y);
		float an = es_atan(e);
		float r = 0.37 + 0.05 * sin(an * 4.0 + age * 15.0 + ph);
		return length(e) < r;
	}
	if (tid == 8) {
		// Terra: torrão ocre facetado girando.
		vec2 r = es_rot(q, age * 8.5 + ph);
		float an = es_atan(r);
		float k = floor((an + 3.14159) / TAU_ES * 7.0);
		float rad = 0.36 + 0.08 * sin(k * 2.3 + sd * 17.0);
		return length(r) < rad;
	}
	if (tid == 9) {
		// Voador: crescente aérea voltada para +x + núcleo de vento.
		bool cres = length(q - vec2(-0.08, 0.0)) < 0.48 && length(q - vec2(-0.44, 0.0)) > 0.34;
		return cres || length(q) < 0.23;
	}
	if (tid == 10) {
		// Psíquico: orbe central (anel e brilhos ficam fora do contorno).
		return length(q) < 0.34;
	}
	if (tid == 11) {
		// Inseto: ferrão quitinoso segmentado apontando +x.
		if (q.x >= -0.40 && q.x <= 0.56) {
			float hw = 0.0;
			if (q.x < -0.10) {
				float u = (q.x + 0.10) / 0.32;
				hw = 0.30 * sqrt(max(0.0, 1.0 - u * u));
			} else {
				hw = 0.30 * (1.0 - (q.x + 0.10) / 0.68);
			}
			return abs(q.y) < max(hw, 0.06);
		}
		return false;
	}
	if (tid == 12) {
		// Pedra: lasca de rocha facetada girando.
		vec2 r = es_rot(q, age * 10.5 + ph);
		return max(abs(r.x) * 0.86 + abs(r.y) * 0.46, abs(r.y) * 1.12 + abs(r.x) * 0.25) < 0.40;
	}
	if (tid == 13) {
		// Fantasma: fogo-fátuo com chama espectral ondulante.
		if (length(q - vec2(0.06, 0.0)) < 0.34) return true;
		if (q.x <= 0.06 && q.x > -0.60) {
			float t = (0.06 - q.x) / 0.66;
			float wob = sin(q.x * 11.0 - age * 16.0 + ph) * 0.13 * t;
			return abs(q.y - wob) < 0.32 * (1.0 - t * 0.84);
		}
		return false;
	}
	if (tid == 14) {
		// Dragão: dardo energético com dois chifres varridos para trás.
		if (length(q) < 0.30) return true;
		if (q.x >= -0.18 && q.x <= 0.54 && abs(q.y) < 0.28 * (1.0 - max(q.x, 0.0) / 0.56)) return true;
		return q.x >= -0.44 && q.x <= 0.04 && abs(abs(q.y) - (0.22 - q.x * 0.48)) < 0.11;
	}
	if (tid == 15) {
		// Sombrio: crescente negra + núcleo aceso.
		bool cres = length(q - vec2(-0.08, 0.0)) < 0.46 && length(q - vec2(-0.42, 0.0)) > 0.32;
		return cres || length(q) < 0.22;
	}
	if (tid == 16) {
		// Aço: estrela metálica de 4 pontas girando.
		vec2 r = es_rot(q, age * 13.0 + ph);
		float star = min(abs(r.x) + abs(r.y) * 2.4, abs(r.y) + abs(r.x) * 2.4);
		return star < 0.48 || length(r) < 0.26;
	}
	if (tid == 17) {
		// Fada: pétala-estrela mágica.
		float u = (q.x - 0.04) / 0.46;
		bool petal = q.x >= -0.36 && q.x <= 0.48 && abs(q.y) < 0.30 * max(0.0, 1.0 - u * u);
		bool star = min(abs(q.x) + abs(q.y) * 2.1, abs(q.y) + abs(q.x) * 2.1) < 0.44;
		return petal || star;
	}
	// Fallback (-1): dardo de energia estilizado.
	return length(q) < 0.35 || (q.x >= 0.0 && q.x <= 0.52 && abs(q.y) < 0.35 * (1.0 - q.x / 0.54));
}

vec3 es_body_color(vec2 q, int tid, float age, float sd, vec3 base_col) {
	float d = length(q);
	float ph = sd * TAU_ES;
	float pulse = 0.5 + 0.5 * sin(age * 16.0 + ph);
	if (tid == 0) {
		vec3 col = mix(vec3(0.86, 0.78, 0.56), vec3(1.0, 0.88, 0.48), step(0.0, q.x - q.y * 0.5));
		if (d < 0.22 || (abs(q.y) < 0.11 && q.x > 0.0)) col = vec3(1.0, 0.98, 0.86);
		return col;
	}
	if (tid == 1) {
		float heat = 1.0 - clamp(d / 0.52, 0.0, 1.0) + (q.x > 0.0 ? 0.14 : -0.15);
		vec3 col = heat > 0.65 ? vec3(1.0, 0.80, 0.22) : (heat > 0.35 ? vec3(1.0, 0.42, 0.10) : vec3(0.76, 0.16, 0.05));
		if (d < 0.21) col = vec3(1.0, 0.98, 0.80);
		return col;
	}
	if (tid == 2) {
		vec3 col = q.y < -0.08 ? vec3(0.62, 0.90, 1.0) : (q.x < -0.15 ? vec3(0.14, 0.42, 0.88) : vec3(0.26, 0.66, 1.0));
		if (d < 0.20 || (q.x > 0.22 && abs(q.y) < 0.12)) col = vec3(0.94, 0.99, 1.0);
		return col;
	}
	if (tid == 3) {
		vec2 r = es_rot(q, age * 11.0 + ph);
		vec3 col = r.y > 0.0 ? vec3(0.16, 0.54, 0.18) : vec3(0.36, 0.82, 0.30);
		if (abs(r.y) < 0.05 && abs(r.x) > 0.18) col = vec3(0.10, 0.34, 0.10);
		else if (abs(r.x) > 0.34) col = vec3(0.66, 0.96, 0.44);
		if (d < 0.19) col = vec3(0.92, 1.0, 0.82);
		return col;
	}
	if (tid == 4) {
		vec3 col = d > 0.28 && q.x < -0.15 ? vec3(1.0, 0.80, 0.12) : vec3(1.0, 0.95, 0.46);
		if (d < 0.22 || (q.x < -0.18 && abs(q.y) < 0.08)) col = mix(vec3(1.0, 0.98, 0.72), vec3(1.0, 1.0, 0.96), 0.6 + 0.4 * pulse);
		return col;
	}
	if (tid == 5) {
		vec3 col = q.y < 0.0 ? vec3(0.74, 0.95, 1.0) : vec3(0.26, 0.68, 0.94);
		float glint_x = -0.42 + 0.96 * fract(age * 2.4 + sd);
		float band = exp(-pow((q.x - glint_x) / 0.12, 2.0));
		if (abs(q.y) < 0.08 || q.x > 0.32 || band > 0.55) col = vec3(0.96, 0.99, 1.0);
		if (d < 0.18) col = vec3(1.0);
		return col;
	}
	if (tid == 6) {
		vec3 col = q.x < -0.24 ? vec3(0.72, 0.16, 0.10) : (q.y < 0.0 ? vec3(1.0, 0.62, 0.20) : vec3(0.88, 0.28, 0.16));
		if (q.x > 0.24 && abs(q.y) < 0.26) col = vec3(1.0, 0.82, 0.48);
		if (d < 0.20) col = vec3(1.0, 0.92, 0.72);
		return col;
	}
	if (tid == 7) {
		float an = es_atan(q);
		vec3 col = q.x + q.y < 0.0 ? vec3(0.84, 0.52, 0.95) : vec3(0.58, 0.20, 0.72);
		if (d > 0.18 && sin(an * 3.0 - age * 8.0 + ph) > 0.65) col = vec3(0.64, 0.96, 0.24);
		if (d < 0.20) col = vec3(0.92, 1.0, 0.74);
		return col;
	}
	if (tid == 8) {
		vec3 col = q.x + q.y < -0.05 ? vec3(0.96, 0.86, 0.56) : (q.y > 0.12 ? vec3(0.56, 0.40, 0.16) : vec3(0.84, 0.68, 0.34));
		if (d < 0.18) col = vec3(1.0, 0.96, 0.78);
		return col;
	}
	if (tid == 9) {
		float front = length(q - vec2(-0.08, 0.0));
		vec3 col = front > 0.35 ? vec3(1.0) : (q.y < 0.0 ? vec3(0.80, 0.92, 1.0) : vec3(0.48, 0.74, 0.98));
		if (d < 0.20) col = vec3(1.0);
		return col;
	}
	if (tid == 10) {
		float an = es_atan(q);
		float arm = sin(an * 2.0 - d * 9.0 + age * 12.0 + ph);
		vec3 col = arm > 0.1 ? vec3(1.0, 0.56, 0.84) : vec3(0.74, 0.20, 0.62);
		if (d < 0.19) col = vec3(1.0, 0.95, 0.99);
		return col;
	}
	if (tid == 11) {
		float rib = mod(floor((q.x + 0.40) * 10.0), 2.0);
		vec3 col = q.y < 0.0 ? vec3(0.80, 0.94, 0.34) : vec3(0.52, 0.72, 0.14);
		if (rib < 0.5 && q.x < 0.26) col = vec3(0.38, 0.54, 0.09);
		if (q.x > 0.34 || d < 0.19) col = vec3(0.96, 1.0, 0.78);
		return col;
	}
	if (tid == 12) {
		vec2 r = es_rot(q, age * 10.5 + ph);
		vec3 col = (q.x + q.y < -0.05) ? vec3(0.88, 0.82, 0.68) : (q.y > 0.12 ? vec3(0.42, 0.36, 0.28) : vec3(0.68, 0.60, 0.46));
		if (abs(r.x - r.y * 0.4) < 0.06 && d > 0.15) col = vec3(0.32, 0.27, 0.21);
		if (d < 0.18) col = vec3(0.98, 0.95, 0.86);
		return col;
	}
	if (tid == 13) {
		vec3 col = d < 0.30 ? vec3(0.44, 0.86, 1.0) : vec3(0.34, 0.26, 0.78);
		if (d < 0.20) col = vec3(0.90, 1.0, 1.0);
		return col;
	}
	if (tid == 14) {
		bool horn = abs(q.y) > 0.20 && q.x < 0.04;
		vec3 col = horn ? vec3(0.94, 0.22, 0.48) : (q.x > 0.24 ? vec3(0.45, 0.84, 1.0) : vec3(0.28, 0.32, 0.96));
		if (d < 0.20) col = vec3(0.88, 0.97, 1.0);
		return col;
	}
	if (tid == 15) {
		float front = length(q - vec2(-0.08, 0.0));
		vec3 col = front > 0.34 ? vec3(1.0, 0.46, 0.84) : vec3(0.14, 0.07, 0.24);
		if (d < 0.19) col = vec3(1.0, 0.88, 0.96);
		return col;
	}
	if (tid == 16) {
		vec2 r = es_rot(q, age * 13.0 + ph);
		vec3 col = (r.y < 0.0) ? vec3(0.78, 0.84, 0.92) : vec3(0.36, 0.42, 0.52);
		float band = exp(-pow((r.x + r.y - sin(age * 8.0 + ph) * 0.45) / 0.14, 2.0));
		col = mix(col, vec3(0.98, 0.99, 1.0), band * 0.85);
		if (d < 0.19) col = vec3(0.98, 0.99, 1.0);
		return col;
	}
	if (tid == 17) {
		vec3 col = (abs(q.y) > 0.22 || q.x > 0.30) ? vec3(1.0, 0.90, 0.56) : (q.y < 0.0 ? vec3(1.0, 0.74, 0.88) : vec3(1.0, 0.42, 0.72));
		if (d < 0.20) col = vec3(1.0, 0.96, 0.99);
		return col;
	}
	// Fallback (-1).
	vec3 col = q.y < 0.0 ? mix(base_col, vec3(1.0), 0.42) : mix(base_col, base_col * 0.72, 0.5);
	if (d < 0.21 || q.x > 0.34) col = mix(base_col, vec3(1.0, 0.98, 0.86), 0.88);
	return col;
}

vec4 es_trail_pixel(vec2 q, int tid, float age, float sd, vec3 base_col) {
	float ph = sd * TAU_ES;
	vec2 cell = floor(q * HALF_GRID);
	if (tid == 0) {
		if (q.x < -0.34 && q.x > -0.92 && abs(q.y) < 0.14) {
			float k = (-q.x - 0.34) / 0.58;
			float blink = mod(cell.x + floor(age * 18.0), 2.0);
			if (blink < 0.5) return vec4(mix(vec3(1.0, 0.96, 0.78), vec3(1.0, 0.82, 0.38), k), 0.9 * (1.0 - k * 0.55));
		}
		return vec4(0.0);
	}
	if (tid == 1) {
		if (q.x < -0.45 && q.x > -0.94 && abs(q.y) < 0.36) {
			float k = (-q.x - 0.45) / 0.49;
			float h = es_hash(cell + vec2(floor(age * 16.0 + sd * 11.0), 1.0));
			if (h > 0.76 + k * 0.14) return vec4(h > 0.9 ? vec3(1.0, 0.92, 0.45) : vec3(1.0, 0.45, 0.10), 0.85 * (1.0 - k * 0.5));
		}
		return vec4(0.0);
	}
	if (tid == 2) {
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float p0 = fract(age * 3.2 + fi * 0.33 + sd);
			vec2 bc = vec2(-0.46 - p0 * 0.44, (fi - 1.0) * 0.18 + sin(age * 10.0 + fi * 2.0) * 0.06);
			if (length(q - bc) < 0.10) return vec4(i == 1 ? vec3(0.94, 0.99, 1.0) : vec3(0.45, 0.86, 1.0), (1.0 - p0 * 0.6) * 0.9);
		}
		return vec4(0.0);
	}
	if (tid == 3) {
		if (q.x < -0.46 && q.x > -0.92 && abs(q.y) < 0.34) {
			float k = (-q.x - 0.46) / 0.46;
			float h = es_hash(cell + vec2(floor(age * 14.0 + sd * 7.0), 3.0));
			if (h > 0.78 + k * 0.12) return vec4(h > 0.9 ? vec3(0.84, 1.0, 0.65) : vec3(0.32, 0.80, 0.28), 0.85 * (1.0 - k * 0.5));
		}
		return vec4(0.0);
	}
	if (tid == 4) {
		float r = length(q);
		if (r > 0.42 && r < 0.82) {
			float h = es_hash(cell + vec2(floor(age * 16.0 + sd * 19.0), 4.0));
			if (h > 0.86) return vec4(h > 0.94 ? vec3(1.0) : vec3(1.0, 0.94, 0.38), 0.95);
		}
		return vec4(0.0);
	}
	if (tid == 5) {
		if (q.x < -0.44 && q.x > -0.92 && abs(q.y) < 0.34) {
			float k = (-q.x - 0.44) / 0.48;
			float h = es_hash(cell + vec2(floor(age * 10.0 + sd * 9.0), 5.0));
			if (h > 0.78 + k * 0.14) return vec4(h > 0.9 ? vec3(1.0) : vec3(0.55, 0.92, 1.0), 0.85 * (1.0 - k * 0.5));
		}
		return vec4(0.0);
	}
	if (tid == 6) {
		if (q.x < -0.44 && q.x > -0.94) {
			for (int i = 0; i < 3; i++) {
				float yy = (float(i) - 1.0) * 0.22;
				float x0 = -0.46 - fract(age * 6.5 + float(i) * 0.37 + sd) * 0.22;
				if (abs(q.y - yy) < 0.06 && q.x <= x0 && q.x > x0 - 0.32) {
					return vec4(i == 1 ? vec3(1.0, 0.88, 0.42) : vec3(1.0, 0.52, 0.18), 0.88);
				}
			}
		}
		return vec4(0.0);
	}
	if (tid == 7) {
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float p0 = fract(age * 2.8 + fi * 0.33 + sd);
			vec2 dc = vec2(-0.46 - p0 * 0.42, (fi - 1.0) * 0.20 + sin(age * 9.0 + fi) * 0.06);
			if (length(q - dc) < 0.10) return vec4(i == 1 ? vec3(0.64, 0.96, 0.24) : vec3(0.76, 0.36, 0.88), (1.0 - p0 * 0.55) * 0.9);
		}
		return vec4(0.0);
	}
	if (tid == 8) {
		if (q.x < -0.42 && q.x > -0.94 && abs(q.y) < 0.36) {
			float k = (-q.x - 0.42) / 0.52;
			float h = es_hash(cell + vec2(floor(age * 12.0 + sd * 15.0), 8.0));
			if (h > 0.74 + k * 0.16) return vec4(h > 0.88 ? vec3(0.95, 0.84, 0.52) : vec3(0.72, 0.56, 0.28), 0.82 * (1.0 - k * 0.55));
		}
		return vec4(0.0);
	}
	if (tid == 9) {
		if (q.x < -0.34 && q.x > -0.92) {
			float echo = length(q - vec2(-0.48, 0.0));
			if (echo < 0.44 && length(q - vec2(-0.74, 0.0)) > 0.34 && echo > 0.34) {
				return vec4(vec3(0.80, 0.92, 1.0), 0.68);
			}
			if (abs(abs(q.y) - 0.24) < 0.06 && q.x > -0.88) {
				return vec4(vec3(0.90, 0.96, 1.0), 0.72 * (1.0 + (q.x + 0.34) / 0.6));
			}
		}
		return vec4(0.0);
	}
	if (tid == 10) {
		float r = length(q);
		float an = es_atan(q);
		float ring_r = 0.58 + 0.05 * sin(an * 4.0 - age * 14.0 + ph);
		if (abs(r - ring_r) < 0.065) {
			return vec4(mix(vec3(0.56, 0.91, 1.0), vec3(1.0, 0.50, 0.82), 0.5 + 0.5 * sin(an * 2.0 + age * 8.0)), 0.82);
		}
		for (int i = 0; i < 2; i++) {
			float a = age * 7.0 + ph + float(i) * 3.14159;
			vec2 sc = vec2(cos(a) * 0.74, sin(a) * 0.56);
			vec2 d = abs(q - sc);
			if ((d.x < 0.08 && d.y < 0.16) || (d.y < 0.08 && d.x < 0.16)) {
				return vec4(length(d) < 0.08 ? vec3(1.0) : vec3(0.56, 0.92, 1.0), 0.95);
			}
		}
		return vec4(0.0);
	}
	if (tid == 11) {
		if (q.x < -0.40 && q.x > -0.92) {
			float k = (-q.x - 0.40) / 0.52;
			float wob = sin(q.x * 16.0 + age * 28.0 + ph) * 0.09;
			if (abs(q.y - wob) < 0.11 * (1.0 - k * 0.6)) {
				return vec4(mix(vec3(0.76, 0.96, 0.30), vec3(0.45, 0.70, 0.14), k), 0.86 * (1.0 - k * 0.5));
			}
		}
		return vec4(0.0);
	}
	if (tid == 12) {
		if (q.x < -0.42 && q.x > -0.92 && abs(q.y) < 0.34) {
			float k = (-q.x - 0.42) / 0.50;
			float h = es_hash(cell + vec2(floor(age * 13.0 + sd * 23.0), 12.0));
			if (h > 0.78 + k * 0.12) return vec4(h > 0.90 ? vec3(0.88, 0.82, 0.68) : vec3(0.54, 0.46, 0.36), 0.85 * (1.0 - k * 0.5));
		}
		return vec4(0.0);
	}
	if (tid == 13) {
		if (q.x < -0.46 && q.x > -0.94 && abs(q.y) < 0.38) {
			float k = (-q.x - 0.46) / 0.48;
			float h = es_hash(cell + vec2(floor(age * 12.0 + sd * 19.0), 13.0));
			if (h > 0.77 + k * 0.14) return vec4(h > 0.89 ? vec3(0.62, 0.96, 1.0) : vec3(0.45, 0.38, 0.92), 0.84 * (1.0 - k * 0.5));
		}
		return vec4(0.0);
	}
	if (tid == 14) {
		if (q.x < -0.34 && q.x > -0.92) {
			float k = (-q.x - 0.34) / 0.58;
			float w1 = 0.16 + 0.08 * sin(q.x * 12.0 + age * 22.0 + ph);
			float w2 = -0.16 - 0.08 * sin(q.x * 12.0 + age * 22.0 + ph + 1.5);
			if (abs(q.y - w1) < 0.09 * (1.0 - k * 0.5)) return vec4(vec3(0.42, 0.82, 1.0), 0.86 * (1.0 - k * 0.5));
			if (abs(q.y - w2) < 0.09 * (1.0 - k * 0.5)) return vec4(vec3(0.94, 0.24, 0.52), 0.86 * (1.0 - k * 0.5));
		}
		return vec4(0.0);
	}
	if (tid == 15) {
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float p0 = fract(age * 2.5 + fi * 0.33 + sd);
			vec2 sc = vec2(-0.42 - p0 * 0.44, sin(age * 10.0 + fi * 2.1 + ph) * 0.16);
			if (length(q - sc) < 0.16 * (1.0 - p0 * 0.45)) {
				return vec4(i == 0 ? vec3(0.68, 0.18, 0.58) : vec3(0.24, 0.10, 0.38), 0.78 * (1.0 - p0 * 0.6));
			}
		}
		return vec4(0.0);
	}
	if (tid == 16) {
		if (q.x < -0.44 && q.x > -0.92 && abs(q.y) < 0.16) {
			float k = (-q.x - 0.44) / 0.48;
			if (abs(q.y) < 0.07) return vec4(mix(vec3(0.95, 0.98, 1.0), vec3(0.56, 0.72, 0.90), k), 0.85 * (1.0 - k * 0.6));
		}
		return vec4(0.0);
	}
	if (tid == 17) {
		if (q.x < -0.36 && q.x > -0.92 && abs(q.y) < 0.42) {
			float k = (-q.x - 0.36) / 0.56;
			float h = es_hash(cell + vec2(floor(age * 14.0 + sd * 29.0), 17.0));
			if (h > 0.76 + k * 0.14) return vec4(h > 0.90 ? vec3(1.0, 0.92, 0.58) : vec3(1.0, 0.68, 0.88), 0.90 * (1.0 - k * 0.45));
		}
		return vec4(0.0);
	}
	// Fallback (-1).
	if (q.x < -0.36 && q.x > -0.92 && abs(q.y) < 0.14) {
		float k = (-q.x - 0.36) / 0.56;
		if (mod(cell.x + floor(age * 16.0), 2.0) < 0.5) {
			return vec4(mix(base_col, vec3(1.0), 0.45), 0.85 * (1.0 - k * 0.55));
		}
	}
	return vec4(0.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 q = (floor(p * HALF_GRID) + 0.5) / HALF_GRID;

	float age = v_custom.x;
	float max_life = max(v_custom.y, 0.2);
	int tid = int(floor(v_custom.z + 0.5));
	float sd = v_custom.w;
	vec3 base_col = v_tint.rgb;

	float fade_in = clamp(age / 0.06 + 0.15, 0.0, 1.0);
	float fade_out = smoothstep(0.0, 0.14, max(max_life - age, 0.0));
	float life_alpha = fade_in * fade_out * v_tint.a;
	if (life_alpha <= 0.01) {
		discard;
	}

	vec3 col = vec3(0.0);
	float alpha = 0.0;

	if (es_body_mask(q, tid, age, sd)) {
		col = es_body_color(q, tid, age, sd, base_col);
		alpha = 1.0;
	} else {
		bool outline = es_body_mask(q + vec2(CELL_STEP, 0.0), tid, age, sd)
			|| es_body_mask(q - vec2(CELL_STEP, 0.0), tid, age, sd)
			|| es_body_mask(q + vec2(0.0, CELL_STEP), tid, age, sd)
			|| es_body_mask(q - vec2(0.0, CELL_STEP), tid, age, sd);
		if (outline) {
			col = es_outline_col(tid, base_col);
			alpha = 1.0;
		} else {
			vec4 tr = es_trail_pixel(q, tid, age, sd, base_col);
			col = tr.rgb;
			alpha = tr.a;
		}
	}

	float final_a = alpha * life_alpha;
	if (final_a <= 0.01) {
		discard;
	}
	COLOR = vec4(col, final_a);
}
