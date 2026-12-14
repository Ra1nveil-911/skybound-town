shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

// Every mote owns a short luminous trail. Both ends of each segment are
// sampled from the same time function so seeking and movie capture agree.
uniform float moment;
uniform vec3 warm : source_color;
uniform vec3 cool : source_color;
uniform float radius = 12.0;
uniform float pace = 1.;
uniform float life = 3.1;
uniform int motif = 0;
uniform float calm = 1.;
uniform float size_bias = 1.;
varying vec3 hue;
varying float intensity;
varying float halo;

vec3 local_at(vec3 direction, float t, float seed) {
	float reach = 1.0 - exp(-t * (1.74 + .55 * seed));
	vec3 p = direction * radius * reach;
	float fall = motif==2 ? 2.47 : 1.72;
	p.y -= fall * t * t;
	p.x += t * t * .28;
	return p;
}

void vertex(){
	float n=INSTANCE_CUSTOM.x;
	float seed=INSTANCE_CUSTOM.y;
	float roll=INSTANCE_CUSTOM.z;
	float seg=INSTANCE_CUSTOM.w;
	float secs=moment*pace;
	float angle=TAU*n;
	vec3 ray;
	float vy=1.-2.*n;
	float phi=fract(n*78.365+seed*.014)*TAU;
	float lat=sqrt(max(.0,1.-vy*vy));
	ray=vec3(cos(phi)*lat,vy,sin(phi)*lat);
	if (motif==1) {
		float axis=seed>.40 ? .19 : -.85;
		ray=vec3(cos(angle),sin(angle)*cos(axis),sin(angle)*sin(axis));
		ray.xz=mat2(vec2(.945,-.327),vec2(.327,.945))*ray.xz;
		ray*=.97+.07*roll;
	} else if (motif==2){
		ray=normalize(vec3(cos(angle),.05+seed*1.85,sin(angle)))*(.69+.42*roll);
	} else if(motif==3){
		float r=.69+.32*cos(5.*angle);
		ray=vec3(cos(angle)*r,sin(angle)*r,roll*.25-.125);
		ray.xz=mat2(vec2(.915,.406),vec2(-.406,.915))*ray.xz;
	} else {
		ray*=.66+.43*roll;
	}
	float j=seg*8.;
	float age=secs-.053*j-.083*roll;
	float lifetime=life*(.56+seed*.44);
	float t=max(.0,age);
	float sparkle=.84+.16*sin(roll*200.+t*(13.+8.*seed));
	float fade=smoothstep(.0,.095,t)*(1.-smoothstep(.28*lifetime,lifetime,t));
	float gain=exp(-.34*j);
	vec3 origin=local_at(ray,t,seed);
	vec3 tip=local_at(ray,max(0.,t-.056),seed);
	float width=(.094+.052*seed)*size_bias*(1.-.31*t/lifetime);
	halo=0.;
	hue=mix(cool,warm,step(.28,seed));
	if(motif==1) hue=mix(warm,cool,step(.40,seed));
	hue=mix(hue,vec3(1.,.78,.4),clamp(t/lifetime-.52,0.,.3));
	intensity=gain*fade*sparkle*(.92+roll*.45);
	if (seg>.95) {
		// Individual soft star at each spark's head.
		age=secs-.083*roll;
		t=max(.0,age);
		origin=local_at(ray,t,seed);
		tip=origin;
		halo=1.;
		width=(.69+.42*seed)*size_bias;
		intensity=.66*smoothstep(.0,.083,t)*(1.-smoothstep(.26*lifetime,lifetime,t))*sparkle;
	}
	if(n<0.) {
		// One rising comet and the broad core of the bloom.
		hue=warm;
		if(n< -1.5){
			float u=clamp(secs/.9,0.,1.);
			origin=vec3(.0);
			tip=origin;
			halo=2.;
			width=radius*(.52+.45*u);
			intensity=secs<0. ? 0. : (.5*exp(-u*6.)+.04*(1.-u))*calm;
		} else {
			float u=secs+.97-.015*j;
			float h=clamp(u/.98,0.,1.);
			origin=vec3(sin(h*7.)*.45,radius*(h-1.)*1.64,0.);
			tip=origin-vec3(.0,.64,.0);
			width=.13*size_bias;
			intensity=smoothstep(.0,.24,u)*(1.-smoothstep(.95,1.075,u))*exp(-j*.19);
		}
	}
	vec3 v=(MODELVIEW_MATRIX*vec4(origin,1.)).xyz;
	vec3 q=(MODELVIEW_MATRIX*vec4(tip,1.)).xyz;
	vec2 d=v.xy-q.xy;
	float dist=length(d);
	vec2 dir=dist<.00001?vec2(1.,0.):d/dist;
	float unit=max(width,max(-v.z,.0)*.00143);
	vec2 xy=dir*((UV.x-.5)*(dist+2.*unit))+vec2(-dir.y,dir.x)*((UV.y-.5)*2.*unit);
	vec3 center=(v+q)*.5;
	center.xy+=xy;
	POSITION=PROJECTION_MATRIX*vec4(center,1.);
	if(intensity<.003) POSITION=vec4(2.,2.,2.,1.);
}
void fragment(){
	vec2 p=UV*2.-1.;
	float d=dot(p,p);
	float l=halo>.5?pow(max(0.,1.-sqrt(d)),2.6):max(0.,1.-p.y*p.y)*smoothstep(.0,.22,1.-abs(p.x));
	vec3 tint=hue;
	if(halo<.5)tint=mix(hue,vec3(1.,.92,.76),.085*l);
	ALBEDO=tint*1.28;
	ALPHA=clamp(l*intensity,0.,1.);
}
