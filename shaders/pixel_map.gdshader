shader_type canvas_item;

// Shader cartográfico em pixel art para Mapa-Múndi e Mapa Regional (GL Compatibility).
// Todos os efeitos são snappeados na grade nativa de pixel art (`tex_size`) para
// manter nitidez 2x com TEXTURE_FILTER_NEAREST.

uniform vec2 tex_size = vec2(616.0, 256.0);
uniform float shimmer_strength = 0.22;
uniform float cloud_strength = 0.08;
uniform float lava_pulse = 0.25;

float map_hash(ivec2 p, int s) {
	uint h = (uint(p.x) * 374761393u) ^ (uint(p.y) * 668265263u) ^ (uint(s) * 2246822519u);
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = h ^ (h >> 16u);
	return float(h) / 4294967296.0;
}

float map_noise(vec2 p, int s) {
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 u = f * f * (3.0 - 2.0 * f);
	ivec2 q = ivec2(i);
	float a = map_hash(q, s);
	float b = map_hash(q + ivec2(1, 0), s);
	float c = map_hash(q + ivec2(0, 1), s);
	float d = map_hash(q + ivec2(1, 1), s);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float map_fbm(vec2 p, int s) {
	return map_noise(p, s) * 0.65 + map_noise(p * 2.07 + vec2(13.0, -7.0), s + 1) * 0.35;
}

float map_bayer(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int a = x ^ y;
	int v = ((a & 1) << 3) | ((y & 1) << 2) | (((a >> 1) & 1) << 1) | ((y >> 1) & 1);
	return (float(v) + 0.5) / 16.0;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = floor(UV * tex_size);
	ivec2 ip = ivec2(p);
	float b = map_bayer(ip);
	float t = TIME;

	// 1. Brilho nítido de ondas no mar em pixel art
	if (c.b > c.r + 0.10 && c.b > 0.35) {
		vec2 flow = p + vec2(-t * 4.5, t * 1.4);
		float crest = sin(flow.x * 0.24 + flow.y * 0.32 + map_noise(p * 0.08, 37) * 2.4);
		float dash_mask = map_noise(vec2(floor(flow.x * 0.28), floor(p.y * 0.5)), 53);
		float wave_cell = map_hash(ivec2(int(floor(flow.x * 0.5)), ip.y), 71);
		if (crest > 0.86 && dash_mask > 0.48 && wave_cell > 0.42) {
			float k = shimmer_strength * (c.g > 0.72 ? 0.55 : 1.0);
			c.rgb = mix(c.rgb, vec3(0.76, 0.98, 1.0), k);
		} else {
			float band = sin(p.x * 0.11 + p.y * 0.18 - t * 1.15);
			float gentle = smoothstep(0.55, 0.95, band) * 0.35;
			if (gentle > b) {
				c.rgb = mix(c.rgb, c.rgb * 1.08 + vec3(0.0, 0.03, 0.05), shimmer_strength * 0.45);
			}
		}
	}

	// 2. Pulso vulcânico de lava (Cinnabar, Mt. Chimney, Stark Mountain)
	if (c.r > 0.72 && c.g > 0.20 && c.g < 0.75 && c.b < 0.28) {
		float pulse = 0.5 + 0.5 * sin(t * 2.6 + p.x * 0.35 + p.y * 0.25);
		vec3 glow = vec3(1.0, 0.90, 0.42);
		c.rgb = mix(c.rgb, max(c.rgb * 1.15, glow), pulse * lava_pulse);
	}

	// 3. Sombras suaves de nuvens com dithering Bayer 4x4
	if (cloud_strength > 0.001) {
		vec2 cp = p / 78.0 + vec2(t * 0.018, t * 0.007);
		float cn = map_fbm(cp, 907);
		float cloud = smoothstep(0.57, 0.68, cn);
		if (cloud > b) {
			float shade_k = clamp(cloud_strength * (0.85 + 0.35 * cloud), 0.0, 0.28);
			c.rgb = mix(c.rgb, c.rgb * vec3(0.80, 0.86, 0.96), shade_k * 1.6);
		}
	}

	// 4. Vinheta cartográfica sutil junto às bordas internas (2-3%)
	vec2 uv_snap = (p + 0.5) / tex_size;
	vec2 edge = min(uv_snap, 1.0 - uv_snap);
	float vig = smoothstep(0.0, 0.05, min(edge.x, edge.y));
	c.rgb *= mix(0.965, 1.0, vig);

	COLOR = c;
}
