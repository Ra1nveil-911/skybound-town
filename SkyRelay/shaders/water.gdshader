shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform float clock_seconds;
uniform float storm=0.;
uniform int kind = 0;
uniform float daylight = 1.0;
uniform vec3 horizon : source_color;
uniform vec3 sun_vector;
uniform sampler2D soundings : filter_linear_mipmap, repeat_disable;
uniform float rain=0.;
uniform vec4 wake=vec4(0.);
uniform float thrust=0.;
varying float crest_height;
varying vec2 swell_slope;
varying vec3 world_point;

float hash(vec2 p) {
	vec3 h = fract(vec3(p.xyx) * vec3(.1031,.103,.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}
float water_noise(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
float wave(vec2 uv, float t) {
	return sin(uv.x*1.4 + uv.y*.76 + t * .92) * .45
		+ sin(uv.y*2.12 - uv.x*.39 - t*1.05)*.32
		+ sin(uv.x * 2.59 + uv.y * 2.1 - t*.47)*.23;
}

void vertex() {
	crest_height=0.;
	swell_slope=vec2(0.);
	if(kind==0){
		vec2 q=VERTEX.xz/1200.;
		VERTEX.xz=1200.*q*(.24+.76*q*q);
		VERTEX.z+=126.*(1.-q.y*q.y);
	}
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	if (kind == 0) {
		vec2 p=world_point.xz;
		float amp=.048+smoothstep(170.,250.,length(p))*(.216+.157*storm);
		vec3 phase=vec3(.119*p.x+.166*p.y,.234*p.x-.093*p.y,.316*p.y+.044*p.x)+clock_seconds*vec3(-1.31,1.62,-1.87);
		vec3 deriv=cos(phase)*vec3(.62,.27,.11);
		swell_slope=amp*vec2(dot(deriv,vec3(.119,.234,.044)),dot(deriv,vec3(.166,-.093,.316)));
		crest_height=dot(sin(phase),vec3(.62,.27,.11));
		VERTEX.y+=amp*crest_height;


	}
}

void fragment() {
	vec2 uv = world_point.xz;
	float t = clock_seconds;
	vec2 flow=uv;
	if(kind==1) flow.y-=t*.94;
	if(kind==3) flow=uv*.74+vec2(.24,-.09)*t;
	vec2 bath=texture(soundings,uv/552.+.5).rg;
	float depth=bath.r*5.-1.;
	if(kind==0)depth=mix(depth,4.,smoothstep(236.,271.,max(abs(uv.x),abs(uv.y))));
	if(kind==1) depth=bath.g*2.-.5;
	if(kind==3) depth=(1.-length((uv-vec2(20.,5.))/vec2(6.62,6.74)))*2.92;
	float d=distance(CAMERA_POSITION_WORLD,world_point);
	float proximity=1.-smoothstep(47.,147.,d);
	float cloud=water_noise(flow*.116+vec2(.011,-.043)*t);
	float lift=water_noise(flow*vec2(.71,1.64)+vec2(t*.19,-t*.36));
	float swash=wave(flow*.68+vec2(lift,cloud)*1.58,t*.71);
	float detail=wave(flow*vec2(2.76,4.22)+swash*1.2,t*1.29);
	float glitter=water_noise(flow*vec2(3.55,8.23)+vec2(.473,.313)*t);
	float roughness=kind==0?.137:(kind==1?.094:.054);
	vec3 eye=normalize(CAMERA_POSITION_WORLD-world_point);
	vec3 surface_normal=normalize(vec3(roughness*(swash+lift-.5),1.,roughness*(detail+glitter-.5+swash*.63)));
	if(kind==0)surface_normal=normalize(surface_normal-vec3(swell_slope.x,0.,swell_slope.y)*1.46);
	float fresnel=pow(1.-clamp(dot(surface_normal,eye),0.,1.),3.);
	float gleam=pow(max(.0,dot(reflect(-eye,surface_normal),sun_vector)),121.);
	float glint=smoothstep(.81,.98,glitter+.13*detail)*proximity;
	vec3 deep=kind==0?vec3(.017,.143,.249):vec3(.024,.245,.293);
	vec3 shallows=kind==0?vec3(.191,.625,.568):vec3(.288,.63,.407);
	float shore=1.-smoothstep(-.06,kind==0?3.38:1.34,depth+.093*swash);
	float depth_tone=clamp(.106+.884*shore+.18*(cloud-.5)+.072*swash,.04,1.);
	vec3 surface=mix(deep,shallows,depth_tone);
	float caustic=1.-smoothstep(.002,.091,abs(detail*.5+.77*(lift-.5)+.09*swash));
	surface+=vec3(.12,.14,.076)*caustic*shore*proximity*.73;
	surface=mix(surface,horizon,.038+fresnel*.59);
	surface+=vec3(.38,.453,.47)*glint+vec3(.62,.55,.28)*gleam*daylight;
	if (kind!=2) {
		NORMAL=normalize((VIEW_MATRIX*vec4(surface_normal,0.)).xyz);
		float edge=depth+.067*swash+.071*(glitter-.5);
		float rim=1.-smoothstep(.02,.144,edge);
		float fringe=(1.-smoothstep(.012,.065,abs(edge-.236-.084*sin(t*.89+cloud*11.))))*smoothstep(.33,.69,lift);
		float wash=(rim*(.41+.49*glitter)+.59*fringe)*(kind==3?.23:1.);
		surface=mix(surface,vec3(.83,.957,.902),clamp(wash,0.,1.));
		if(rain>.01) {
			vec2 cell=uv*2.4;
			float cycle=fract(t*1.86+hash(floor(cell)));
			float ring=abs(length(fract(cell)-.5)-.43*cycle);
			surface+=vec3(.32,.434,.49)*rain*proximity*(1.-cycle)*(1.-smoothstep(.01,.035,ring));
		}
	}
	if (kind == 2) {
		float across = uv.x - 50. - 9. * sin((uv.y+40.)/19.) - 4. * cos(uv.y/9.);
		float drop = world_point.y - .34 * uv.y;
		vec2 plunge = vec2(across*2.14, drop*.29+t*3.81);
		float ribbon = water_noise(plunge + .35*water_noise(plunge*.44));
		float bubbles = water_noise(plunge*vec2(3.7,4.1) + vec2(0.,t*4.3));
		float whiteness = smoothstep(.15,.9,ribbon*.56 + bubbles*.29 + .16*water_noise(plunge*1.72));
		float spray = 1.-smoothstep(3.2,7.,world_point.y);
		float strands=water_noise(plunge*vec2(4.3,.56)+.27*ribbon);
		surface = mix(vec3(.065,.362,.53),vec3(.85,1.,.95),clamp(.78*whiteness+.32*strands+.43*spray,0.,1.));
	}
	if (kind == 1) {
		float pool = 1.-smoothstep(-99.,-91.,uv.y);
		float froth = water_noise(uv*2.27-vec2(0,t*.97));
		surface = mix(surface,vec3(.74,.95,.93),pool*(.24+.7*froth));
	}
	if (kind==0) {
		float comb=water_noise(uv*vec2(.55,1.31)+vec2(t*.39,t*.98));
		float lace=water_noise(uv*.26+vec2(.16,-.3)*t+cloud);
		float cap=smoothstep(.61,.91,crest_height+.28*swash+.32*(comb-.55)+.18*storm);
		float veins=smoothstep(.47,.81,comb+.28*detail);
		float tide=sin(5.2*depth-t*1.39+3.6*cloud);
		float breakers=shore*smoothstep(.53,.97,tide)*(.26+.52*veins);
		vec3 cold=mix(vec3(.009,.072,.152),vec3(.073,.351,.354),.18+.49*cloud+.24*crest_height+.15*comb);
		surface=mix(surface,cold+.18*fresnel*horizon+.07*gleam,storm*.79);
		surface+=vec3(.012,.047,.041)*crest_height;
		float foam=cap*(.21+.37*veins+.26*lace)+breakers;
		if(thrust>.01){
			vec2 offset=uv-wake.xy;
			float along=dot(offset,wake.zw);
			float beam=abs(dot(offset,vec2(-wake.w,wake.z)));
			float width=1.44+max(along,0.)*.31;
			float fringe=abs(beam-width+.38*swash+.54*(lace-.5));
			float bow=(1.-smoothstep(.11,.6+.036*abs(along),fringe))*smoothstep(-3.1,.6,along);
			float trail=(1.-smoothstep(.15,width,beam))*smoothstep(1.74,3.73,along);
			foam+=thrust*(bow*.87+trail*.66)*(.3+.58*veins+.36*lace)*(1.-smoothstep(6.,29.,along));
		}
		surface=mix(surface,vec3(.76,.935,.95),clamp(foam,0.,.94));
		surface+=vec3(.17,.193,.204)*gleam*daylight*(1.-storm);

	}
	ALBEDO = surface;
	ROUGHNESS = .36;
	SPECULAR = .33;
	EMISSION = surface * (.055 + .07*daylight + (kind==2 ? .085 + .42*daylight : 0.));
}
