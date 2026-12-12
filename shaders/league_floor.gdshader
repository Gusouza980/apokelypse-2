shader_type canvas_item;
// Mosaico no plano de arte de 2 px. A muralha ocupa as 14 últimas linhas do disco.
#include "res://shaders/scenery_common.gdshaderinc"
uniform vec2 center;
uniform float radius;
uniform float stage;
uniform sampler2D reliefs : source_color, filter_nearest, repeat_disable;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

#include "res://shaders/league_seal.gdshaderinc"

// Dois estandartes nas laterais. As quatro pedras no alto acendem conforme a travessia avança.
vec3 standard(vec2 p, int s, vec3 base, vec3 jewel, vec3 col, float tick) {
	vec2 q = vec2(abs(p.x)-320.0, p.y);
	if (abs(q.x)>80.0 || abs(q.y)>180.0) return col;
	// Nichos escavados na arquibancada, com arco de aduelas e degraus iluminados.
	float arch = length(vec2(q.x,min(q.y+72.0,0.0)));
	float arc_id = q.y < -72.0 ? atan(q.y+72.0,q.x+0.01)*5.09 : q.y/16.0;
	if (q.y<124.0 && arch<76.0) {
		if (arch<57.0) col = mix(col,base*0.14,0.73);
		else {
			float lum = 0.58+0.09*sin(floor(arc_id)*127.0);
			if (arch<61.0 || arch>73.0 || fract(arc_id)<0.06) lum *= 0.41;
			if (abs(arch-63.0)<1.0 || abs(arch-72.0)<1.0) lum += 0.35;
			col = base*lum;
		}
	}
	if (abs(q.y-123.0)<14.0 && abs(q.x)<79.0) {
		float sy = mod(q.y-109.0,7.0);
		col = base * (sy<1.0 ? 1.1 : (sy<3.0 ? 0.71 : 0.39));
	}
	if (abs(q.y-122.0)<45.0 && abs(q.x)<48.0) {
		ivec2 uv = ivec2(q)+ivec2(48,-70);
		if (uv.y>=0 && uv.y<80) {
			vec4 carving = texelFetch(reliefs,uv+ivec2(96*2,s*80),0);
			col = mix(col,carving.rgb*0.77,carving.a);
		}
	}
	vec3 edge = vec3(0.08,0.055,0.10);
	vec3 gilt = vec3(0.81,0.54,0.22);
	vec3 light = vec3(1.0,0.88,0.56);
	float x = abs(q.x);
	// Correntes e travessa de bronze.
	if (abs(x-38.0)<3.0 && q.y < -90.0 && q.y > -126.0) col = mod(q.y,7.0)<2.0 ? edge : gilt*0.7;
	if (x < 64.0 && abs(q.y+90.0)<6.0) col = q.y < -92.0 ? light : (q.y < -88.0 ? gilt : edge);
	if (abs(x-63.0)+abs(q.y+90.0) < 9.0) col = mix(gilt,light,step(63.0,x));
	if (abs(x-38.0)+abs(q.y+126.0)<6.0) col = gilt;
	if (abs(q.y+87.0)<9.0 && abs(x-38.0)<5.0) col = x<39.0 ? light : gilt;
	// Seda com dobra e bainha em ponta, franjas e bordado do sinete.
	float flutter = floor(sin(q.y*0.045-tick*0.36)*clamp((q.y+84.0)/48.0,0.0,4.0));
	q.x += flutter;
	x = abs(q.x);
	float hem = q.y + floor(x*0.72);
	if (q.y > -86.0 && x <= 49.0 && hem < 114.0) {
		float pleat = floor(sin(q.x*0.15+q.y*0.012)*2.0)*0.06;
		col = base * (0.70+pleat);
		if (x>46.0 || hem>111.0) col = edge;
		else if (x>43.0 || abs(x-39.0)<1.0 || abs(hem-101.0)<2.0) col = gilt*(0.9+pleat);
		else if (hem>105.0) col = mod(q.x,4.0)<2.0 ? gilt : edge;
		else if (x<37.0 && abs(q.y)<38.0) {
			float ring = length(q);
			if (abs(ring-34.0)<1.0 || abs(ring-31.0)<1.0) col = gilt;
			if (seal(q,s)) col = jewel*(0.94+pleat);
		}
		if (x+abs(q.y-58.0)<7.0) col = light;
		if (abs(q.x)<32.0 && abs(q.y+60.0)<8.0) {
			float n = floor((q.x+32.0)/16.0);
			float d = abs(mod(q.x,16.0)-8.0)+abs(q.y+60.0);
			if (d<7.0) col = d>=5.0 ? gilt : (n<=float(s) ? jewel : edge);
		}
	}
	return col;
}


void fragment() {
	vec2 p = floor((world - center) * 0.5);
	float r = length(p);
	float gap = radius * 0.5 - r;
	int s = int(stage);
	float tick = floor(TIME * 8.0);
	vec3 base = vec3(0.19,0.38,0.52);
	vec3 jewel = vec3(0.56,0.96,1.0);
	if (s == 1) { base = vec3(0.46,0.26,0.19); jewel = vec3(1.0,0.63,0.26); }
	if (s == 2) { base = vec3(0.27,0.17,0.38); jewel = vec3(0.81,0.5,1.0); }
	if (s == 3) { base = vec3(0.24,0.28,0.42); jewel = vec3(1.0,0.84,0.34); }
	vec3 gold = vec3(0.91,0.7,0.35);
	vec3 ink = base * 0.29;
	float grain = sc_hash(ivec2(p), 90);
	float theta = atan(p.y, p.x + 0.001);
	float arc = fract(theta * 5.093);
	vec3 col;
	if (gap < 0.0) {
		// Terraços em degraus, braseiros e, na última sala, o mar de nuvens sob o campo.
		float step_r = mod(-gap, 24.0);
		float tier = floor(-gap / 24.0);
		col = base * (step_r < 4.0 ? 0.32 : 0.5);
		if (step_r < 1.0 || arc < 0.025) col = ink;
		if (s == 3 && gap < -28.0) {
			float cloud = sc_fbm((p + vec2(tick, 0.0))/62.0, 81);
			col = base * (0.55 + floor(6.0 * cloud) * 0.22);
		}
		if (tier < 2.0) {
			float x = (arc-0.5)*44.0;
			float y = step_r-12.0;
			float lamp = abs(x) + abs(y)*0.64;
			col += jewel*max(0.0, 1.0-lamp/10.0)*0.16;
			if (lamp<5.5) col=ink;
			if (lamp<4.1) col=gold*0.77;
			if (lamp<3.0) col=jewel*(0.86+sin(tick+floor(theta*32.0))*0.12);
			if (lamp<1.3) col=vec3(1.0,0.95,0.78);
		}
		col *= 1.0 - smoothstep(16.0, 188.0, -gap) * 0.84;
		col = standard(p, s, base, jewel, col, tick);
	} else if (gap < 14.0) {
		col = base * (gap < 3.0 ? 1.45 : 0.68);
		if (arc < 0.025 || gap > 12.0) col = ink;
		if (abs(gap - 7.0) + abs(arc - 0.5)*29.0 < 5.0) col = jewel * (0.85 + 0.15*sin(tick*0.4 + theta*4.0));
		if (gap < 1.0 || abs(gap - 11.0) < 0.6) col = gold;
	} else {
		vec2 size = s == 1 ? vec2(40.0, 10.0) : vec2(20.0);
		vec2 q = p;
		q.x += mod(floor(p.y/size.y),2.0) * size.x * 0.5;
		vec2 l = mod(q, size);
		float tile = sc_hash(ivec2(floor(q/size)), 73);
		col = base * (0.86 + 0.21 * tile + 0.07 * grain);
		if (min(l.x,l.y) < 1.0) col *= 0.72;
		else if (min(l.x,l.y) < 2.0) col *= 1.12;
		if (s == 0 && mod(p.x+p.y*0.5-tick, 96.0) < 6.0) col += jewel * 0.058;
		if (s == 1 && mod(l.y + tile*4.0, 4.0) < 1.0) col *= 0.93;
		if (s == 2 && grain > 0.985) col += jewel * 0.16;
		if (s == 3 && abs(length(vec2(l.x-10.0, l.y*0.55))-10.0)<0.65) col *= 1.2;
		if (abs(r-38.0)<2.0 || abs(r-43.0)<0.8 || (abs(p.y)<1.0 && r>43.0)) col = mix(col, gold,0.58);
		if (r<35.0 && seal(p,s)) col = mix(col, jewel, 0.62);
		if (abs(gap-22.0)<1.0 || abs(gap-30.0)<1.0) col = mix(col,jewel,0.68);
		if (abs(gap-26.0)+abs(arc-0.5)*14.0 < 3.0) col = gold;
	}
	COLOR = vec4(col, 1.0);
}
