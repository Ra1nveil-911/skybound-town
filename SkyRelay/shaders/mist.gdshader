shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform float clock_seconds;
uniform float daylight;
uniform bool spray;
uniform float seed;

float hash(vec2 p){
	vec3 h=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	h+=dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}
float noise(vec2 p) {
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}

void fragment() {
	vec2 mid=(UV-.5)*2.;
	float t=clock_seconds;
	vec2 shift=spray ? vec2(.11*t,.84*t) : vec2(-.10*t,-.013*t);
	vec2 sample_point=mid*vec2(3.,1.7)+shift+vec2(seed,seed*6.);
	float field=noise(sample_point)*.53+noise(sample_point*2.62)*.29+noise(sample_point*6.8)*.18;
	float edge=1.-smoothstep(.10,1.,dot(mid,mid));
	float density=smoothstep(.13,.87,field)*edge;
	float near_fade=smoothstep(1.,spray?4.:18.,length(VERTEX));
	ALBEDO=mix(vec3(.11,.16,.28),vec3(.83,.96,1.),daylight);
	ALPHA=density*near_fade*(spray?.68:.37);
}
