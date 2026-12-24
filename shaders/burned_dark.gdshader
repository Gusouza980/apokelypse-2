shader_type canvas_item;

// O escuro das entradas da Torre Queimada (scripts/intro_burned.gd; plano docs/plans/2026-12-24-johto.md, "J6 (entrada e arena)").
// Um quad por cima do mundo: `dark` é o quanto a noite fecha e `pool` são as poças de luz (o relâmpago do Raikou, as vigas
// acesas do Entei), que só devolvem o que já estava lá: nada fica mais claro do que a arena é. Quatro degraus, pontilhados
// na grade de arte. Só existe durante a entrada.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float dark = 0.0;
uniform vec4 pool[8]; // xy em px de mundo, z raio, w força
uniform vec3 tint = vec3(0.02, 0.024, 0.045);

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	ivec2 ap = ivec2(floor((wpos - center) / SC_PX));
	float light = 0.0;
	for (int i = 0; i < 8; i++) {
		if (pool[i].w > 0.0) {
			float d = length((wpos - pool[i].xy) * vec2(1.0, 1.3)) / pool[i].z;
			light = max(light, pool[i].w * clamp((1.0 - d) * 2.4, 0.0, 1.0));
		}
	}
	float k = dark * (1.0 - light);
	COLOR = vec4(tint, floor(k * 4.0 + sc_bayer(ap) * 0.999) / 4.0 * 0.94);
}
