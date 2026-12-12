#include "res://shaders/league_seal.gdshaderinc"

uniform int hall = -1;
uniform vec2 hall_origin;
uniform float hall_wave = -1.0;
uniform sampler2D reliefs : source_color, filter_nearest, repeat_disable;

// Um plano de cristal fraturado. Duas famílias de veios, com uma aresta clara e a sombra refratada sob ela.
vec3 lake(vec2 p, float cloud, float b, float t) {
	float vein = sc_fbm(p/49.0, 1123);
	float depth = floor(clamp(cloud*6.0 + vein*2.0 + b*0.3,0.0,8.0))/8.0;
	vec3 c = mix(vec3(0.065,0.19,0.39),vec3(0.27,0.67,0.78),depth);
	float band = mod(p.x + floor(p.y*0.56) + floor(vein*7.0), 89.0);
	if (band<9.0 || (band>13.0 && band<16.0)) c += vec3(0.035,0.06,0.065);
	float crack = abs(vein-0.49);
	if (crack < 0.017 && cloud<0.49) c *= 0.78;
	if (crack < 0.008 && cloud<0.48) c += vec3(0.09,0.24,0.23);
	if (cloud > 0.61) {
		float frost = floor((cloud-0.61)*17.0+b*0.55);
		c = mix(c,vec3(0.61,0.85,0.93),clamp(frost*0.12,0.0,0.6));
		if (frost==1.0) c += vec3(0.065,0.08,0.09);
	}
	float glint = mod(p.x + floor(p.y*0.56) - floor(t*9.0), 180.0);
	if (glint<9.0 && band<17.0) c += vec3(0.065,0.09,0.10);
	return c;
}

// A madeira do dojo segue o veio. A cripta e a torre recebem cantaria com juntas desencontradas.
vec3 masonry(vec2 p, float cloud, float b, float t) {
	bool oak = hall==1;
	vec2 slab = oak ? vec2(84.0,14.0) : vec2(32.0,24.0);
	vec2 u = p;
	u.x += mod(floor(p.y/slab.y),2.0)*slab.x*0.5;
	vec2 q = mod(u,slab);
	float key = sc_hash(ivec2(floor(u/slab)),1200);
	vec3 c = mix(f_moss[0], f_moss[3], 0.16 + cloud*0.54 + floor(key*4.0)*0.09);
	if (oak) {
		float fiber = sc_noise(vec2(p.x/25.0, p.y*0.76),1301);
		c *= 0.87 + floor(fiber*5.0)*0.055;
		if (abs(q.x-3.0)<1.0 && abs(q.y-6.0)<1.0) c *= 0.56;
		if (abs(q.x-3.0)<1.0 && q.y==7.0) c *= 1.14;
	} else if (hall==2) {
		float ivy = sc_fbm(p/15.0,801) * 0.36 + cloud + b*0.025;
		if (ivy>0.79) c = mix(c, vec3(0.14,0.15,0.29),0.54);
		if (ivy>0.90) c = vec3(0.17,0.27,0.34);
	} else {
		float scallop = length(vec2(q.x-16.0,q.y*0.81));
		if (abs(scallop-15.0)<0.75) c *= 1.12;
		if (abs(scallop-17.0)<0.8) c *= 0.91;
		float light = sc_noise(p/86.0 + vec2(t*0.08,0.0),313);
		c += vec3(0.032,0.035,0.038)*floor(light*4.0);
	}
	if (min(q.x,q.y)<1.0) c *= 0.64;
	else if (min(q.x,q.y)<2.0) c *= 1.15;
	if (min(slab.x-q.x,slab.y-q.y)<2.0) c *= 0.86;
	if (hall!=1 && key<0.38 && abs(q.y-q.x*0.75+floor(cloud*19.0)-10.0)<0.7 && q.x<16.0) c*=0.73;
	return c;
}

// As réguas de metal atravessam as juntas e unem o selo central aos quatro pedestais.
vec3 inlay(vec3 c, vec2 q, vec3 shine, float wear, float t) {
	float d = length(q);
	vec2 a = abs(q);
	float l = min(a.x,a.y);
	vec3 metal = mix(vec3(0.82,0.56,0.26),shine,hall==0 ? 0.68 : 0.15);
	float k = 0.34 + wear*0.27;
	if (l<12.0 && d>97.0) {
		c *= 0.88;
		if (l==9.0 || l==6.0) c = mix(c,metal,k*0.8);
		if (abs(mod(d,32.0)-16.0)+l<4.0) c = mix(c,metal,k*0.62);
	}
	if (d>110.0) return c;
	float theta = atan(q.y,q.x+0.01);
	float n = abs(fract(theta*3.81972+0.5)-0.5);
	float arm = abs(fract(theta*1.90986+0.5)-0.5);
	float facet = abs(fract(theta*0.95493+0.5)-0.5);
	float scallop = d + floor(arm*22.0);
	if (hall==1) scallop = d + floor(abs(sin(theta*4.0))*8.0);
	if (hall==2) scallop = d + floor(abs(cos(theta*6.0))*9.0);
	if (hall==3) scallop = d + floor(fract(theta*2.54648)*10.0);
	if (d<99.0) c *= 0.91;
	if (d>81.0 && d<97.0) {
		c = mix(c, f_moss[0], 0.49);
		if (n<0.035) c *= 0.68;
		if (abs(d-89.0)+n*20.0<6.0) c=mix(c,metal,k);
	}
	if (abs(d-98.0)<1.0 || abs(d-80.0)<1.3 || abs(d-76.0)<0.7) c = mix(c,metal,k);
	if (abs(d-100.0)<1.0 || abs(d-82.0)<1.0) c*=0.75;
	if (d<76.0) {
		c = mix(c,f_moss[0],0.24);
		if (abs(scallop-74.0)<1.0 || abs(scallop-69.0)<0.8 || abs(d-52.0)<0.95) c=mix(c,shine,k*0.7);
		if (abs(d-57.0)+arm*20.0<3.5) c=mix(c,metal,k);
		if (facet<0.014 && d>52.0 && d<68.0) c=mix(c,shine,k*0.52);
		if (d<50.0 && seal(q*0.62,hall)) c=mix(c,shine,k*0.82);
	}
	if (abs(d-89.0)+arm*39.0<4.0) c=mix(c,shine,0.66+0.18*sin(t*2.0+theta*6.0));
	return c;
}

vec3 league_tiles(vec2 p,float t) {
	vec2 q = mod(p+vec2(256.0,192.0),vec2(512.0,384.0))-vec2(256.0,192.0);
	vec3 shine = hall==0 ? vec3(0.63,0.97,1.0) : (hall==1 ? vec3(1.0,0.65,0.31) : (hall==2 ? vec3(0.47,0.93,0.83) : vec3(1.0,0.84,0.43)));
	float cloud = sc_fbm(p/81.0,1441);
	float b = sc_bayer(ivec2(p));
	vec3 c = hall==0 ? lake(p,cloud,b,t) : masonry(p,cloud,b,t);
	float wear = sc_hash(ivec2(p),111);
	c = inlay(c,q,shine,wear,t);
	c *= 0.98 + floor(wear*3.0)*0.02;
	if (hall_wave>=0.0) {
		float front = abs(length(p-hall_origin)-hall_wave);
		if (front<32.0) c = mix(c,shine,floor((32.0-front)*0.25)*0.085);
	}
	return c;
}

// Relevos agrupados por fundação. O solo e a base respondem à mesma luz, antes do clima.
// A âncora fica no chão livre. A parte alta pode recobrir a beira da água sem cortar a silhueta.
vec3 league_relief(vec3 col, vec2 p, float t) {
	vec2 span = vec2(128.0,96.0);
	ivec2 id = ivec2(floor(p/span));
	vec2 offset = vec2(sc_hash(id,136),sc_hash(id,453));
	vec2 anchor = vec2(id)*span + vec2(64.0,65.0) + floor((offset-0.5)*vec2(30.0,12.0));
	vec2 rel = p-anchor;
	vec2 local = mod(anchor+vec2(256.0,192.0),vec2(512.0,384.0))-vec2(256.0,192.0);
	float roll = sc_hash(id,391+hall);
	if (length(local)<130.0 || roll<0.21 || abs(rel.x)>=48.0 || rel.y < -58.0 || rel.y>=22.0) return col;
	if (kind_at(ivec2(floor(anchor/16.0)))!=FLOOR) return col;
	int variant = int(floor((roll-0.21)*5.05));
	// As peças altas flanqueiam o caminho. Nos outros pontos há entulho e peças quebradas.
	if (abs(local.y)<98.0 && abs(local.x)<216.0) {
		variant = local.y<0.0 ? 0 : (local.x>0.0 ? 3 : 2);
	} else {
		variant = max(variant,2);
	}
	if (offset.x<0.48) rel.x *= -1.0;
	ivec2 uv = ivec2(rel)+ivec2(48+variant*96,58+hall*80);
	vec4 paint = texelFetch(reliefs,uv,0);
	float foot = length(vec2(rel.x*0.64,rel.y));
	float scale = variant==0 ? 1.0 : (variant==3 ? 0.54 : 0.76);
	// A sombra começa sob a peça e termina na emenda da laje. O veio do gelo nasce sob o cristal.
	float shade = max(0.0,1.0-foot/(24.0*scale));
	col *= 1.0 - floor(shade*6.0)*0.042;
	if (hall==0 && rel.y>=0.0 && rel.y<20.0) {
		float ripple = floor(sin(floor(rel.y*0.6)+floor(t*4.0))*1.6);
		vec4 reflect_ice = texelFetch(reliefs,ivec2(clamp(uv.x+int(ripple),variant*96,variant*96+95),58-int(rel.y*2.0)),0);
		col = mix(col,reflect_ice.rgb,reflect_ice.a*0.38*(1.0-rel.y/20.0));
	} else if (hall!=0 && variant<3) {
		float step_d = max(abs(rel.x)*0.39,abs(rel.y)) + 0.14*abs(rel.x);
		if (step_d<15.0) col*=0.78;
		if (abs(step_d-13.0)<0.65) col = mix(col,f_moss[4],0.64);
		if (abs(step_d-11.0)<0.65) col = mix(col,f_moss[0],0.65);
	}
	vec3 c = mix(col,paint.rgb,paint.a);
	float pulse = sin(t*3.0+offset.x*23.0);
	if (hall==0) {
		float vein = abs(rel.y - floor(rel.x*0.29) - floor(3.0*sin(rel.x*0.38)));
		if (rel.y<-7.0 && variant<3) {
			float shift = floor(rel.y*0.55);
			float shadow = abs(rel.x+shift) + abs(rel.y+11.0)*0.59;
			if (shadow < 23.0*scale) c *= 1.0-(1.0-paint.a)*0.15;
		}
		if (vein<1.0 && paint.a<0.4) c = mix(c,vec3(0.64,0.95,1.0),0.4*(1.0-abs(rel.x)/48.0));
		if (paint.g>0.72) c += paint.a*vec3(0.045,0.07,0.08)*pulse;
	} else if (hall==1 && variant==0) {
		c += vec3(0.21,0.095,0.025)*max(0.0,1.0-length(rel+vec2(0.0,35.0))/22.0)*(0.75+0.25*sin(t*12.0));
	} else if (hall==2) {
		c += vec3(0.03,0.18,0.13)*max(0.0,1.0-length(vec2(abs(rel.x)-16.0,rel.y+11.0))/16.0)*(0.7+0.3*pulse);
	}
	return c;
}
