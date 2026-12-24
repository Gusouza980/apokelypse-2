shader_type canvas_item;

// Caminho do que vai rolar (Ginásio de Goldenrod, J5; GoldenrodMarks): beiras tracejadas que correm, pegadas de casco e divisas no
// rumo. Tudo em px de arte. UV = (px ao longo, px de través); COLOR.r = nível da batida ÷ 8, COLOR.g = 1 rumo travado,
// COLOR.b = 1 bola de corda (estrelas no lugar dos cascos), COLOR.a = presença.

uniform sampler2D bits : filter_nearest, repeat_disable;
uniform float half_w = 30.0;

const vec3 INK = vec3(0.133, 0.063, 0.122);

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	// UV no centro do px de arte: o trecho é inclinado, a grade não.
	vec2 snap = (floor(wpos * 0.5) + 0.5) * 2.0 - wpos;
	vec2 gx = dFdx(UV) / max(abs(dFdx(wpos.x)), 0.0001) * sign(dFdx(wpos.x));
	vec2 gy = dFdy(UV) / max(abs(dFdy(wpos.y)), 0.0001) * sign(dFdy(wpos.y));
	vec2 q = UV + gx * snap.x + gy * snap.y;
	float t = floor(TIME * 12.0) / 12.0;
	ivec2 ap = ivec2(floor(wpos * 0.5));
	float n = abs(q.y);
	int level = int(COLOR.r * 8.0 + 0.5);
	bool locked = COLOR.g > 0.5;
	bool toy = COLOR.b > 0.5;
	vec3 hot = toy ? vec3(0.45, 0.93, 1.0) : (level < 2 ? vec3(1.0, 0.86, 0.38) : (level < 4 ? vec3(1.0, 0.47, 0.40) : vec3(0.80, 0.58, 1.0)));
	vec4 col = vec4(0.0);
	if (n < half_w && (ap.x + ap.y) % 2 == 0) col = vec4(INK, 0.34); // o chão escurece sob a pista
	float run = mod(q.x - t * (locked ? 260.0 : 90.0), 36.0);
	if (n >= half_w - 8.0 && n < half_w && (locked || run < 24.0)) {
		col = n < half_w - 6.0 || n >= half_w - 2.0 ? vec4(INK, 0.9) : vec4(hot, 1.0);
	}
	// Pegadas: um par a cada 64 px, um pé à frente do outro.
	float step_ = mod(q.x, 64.0) - 32.0;
	float side = mod(floor(q.x / 64.0), 2.0) < 1.0 ? 1.0 : -1.0;
	ivec2 cell = ivec2(floor(vec2(step_, q.y - side * 9.0) * 0.5)) + 16;
	if (cell.x >= 0 && cell.y >= 0 && cell.x < 32 && cell.y < 32) {
		float mark = texelFetch(bits, cell + ivec2(toy ? 320 : 128, 0), 0).a;
		if (mark > 0.5) col = vec4(mix(hot, vec3(1.0), 0.45), 0.95);
		else if (texelFetch(bits, clamp(cell - ivec2(1), ivec2(0), ivec2(31)) + ivec2(toy ? 320 : 128, 0), 0).a > 0.5) col = vec4(INK, 0.8);
	}
	// Divisas no rumo, correndo.
	float c = mod(q.x + n * 0.9 - t * (locked ? 300.0 : 130.0), 128.0);
	if (n < half_w - 9.0 && c < 14.0 && n > 2.0) col = c < 3.0 || c > 11.0 ? vec4(INK, 0.9) : vec4(hot, 1.0);
	col.a *= COLOR.a;
	COLOR = col;
}
