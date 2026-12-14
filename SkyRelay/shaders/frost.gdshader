shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform vec3 sun_vector;
uniform vec3 horizon : source_color;
uniform float daylight = 1.0;
uniform float storm = 0.0;
uniform float clock_seconds;
uniform mat4 abbey_inverse;
uniform sampler2D abbey_glint : filter_linear_mipmap, repeat_disable;
varying vec3 pos;

vec2 seed(vec2 p) {
	vec3 q=fract(p.xyx*vec3(.1031,.103,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.xx+q.yz)*q.zy);
}
float vein(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(seed(i).x,seed(i+vec2(1.,0.)).x,f.x),
		mix(seed(i+vec2(0.,1.)).x,seed(i+vec2(1.)).x,f.x),f.y);
}
// Voronoi edge distance, with an adjacent layer refracted below the surface.
vec2 crystal(vec2 p) {
	vec2 id=floor(p), f=fract(p);
	vec2 best=vec2(8.);
	for(int x=-1;x<=1;x++) {
		for(int y=-1;y<=1;y++) {
			vec2 n=vec2(float(x),float(y));
			vec2 v=n-f+.125+.75*seed(id+n);
			float d=dot(v,v);
			best=vec2(min(best.x,d),min(best.y,max(best.x,d)));
		}
	}
	return vec2(sqrt(best.y)-sqrt(best.x),sqrt(best.x));
}
void vertex() {
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment() {
	vec2 p=pos.xz-vec2(-49.,-146.);
	vec3 eye=normalize(CAMERA_POSITION_WORLD-pos);
	vec2 local=p/vec2(13.05,9.62);
	float a=atan(local.y,local.x+.00001);
	float shore=length(local)/(1.+.079*cos(3.*a-.55)+.055*sin(5.*a+.9)+.038*cos(7.*a-.4)+.019*sin(12.*a));
	float wash=vein(p*.33)*.56+.29*vein(p*.93)+.15*vein(p*4.);
	float grain=vein(p*18.);
	float snow=smoothstep(.84,1.09,shore+.29*(wash-.5)+.04*grain);
	vec2 bend=vec2(vein(p*.94),vein(p*2.3))-.5;
	vec2 field=p*vec2(.286,.361)+.094*bend+.014*(grain-.5);
	vec2 fissure=crystal(field);
	float width=max(.002,fwidth(fissure.x)*.6);
	float cracks=(1.-smoothstep(.001,.005+width,fissure.x))*smoothstep(.29,.66,wash);
	float fracture=1.-smoothstep(.003,.024,crystal(field-eye.xz*.044).x);
	vec2 under=(p-eye.xz*.28)*3.5;
	float air=(1.-smoothstep(.03,.13,length(fract(under)-.5)))*step(.86,seed(floor(under)).y);
	float fresnel=pow(1.-max(eye.y,0.),3.);
	vec3 ice=mix(vec3(.028,.19,.332),vec3(.298,.687,.764),.74*wash+.29*shore);
	ice+=vec3(.074,.119,.146)*fracture+vec3(.42,.674,.78)*cracks;
	float rim=smoothstep(.72,1.06,shore+.22*wash);
	ice+=vec3(.024,.074,.1)*rim*(.24+.76*grain);
	ice+=.12*air+.038*(grain-.5)+.057*smoothstep(.65,.88,wash);
	vec3 view_normal=normalize(vec3(.052*bend.x,1.,.054*bend.y));
	vec3 ray=reflect(-eye,view_normal);
	float light=pow(max(0.,dot(ray,sun_vector)),96.);
	float ridge=1.-smoothstep(.25,.46,ray.y+.124*sin(9.*ray.x+ray.z)+.071*sin(26.*ray.z));
	vec3 reflection=mix(horizon,vec3(.24,.41,.56),ridge*.71);
	// Intersect reflected rays in the same local frame as the door and steps.
	vec3 foot=(abbey_inverse*vec4(pos,1.)).xyz;
	vec3 beam=(abbey_inverse*vec4(ray,0.)).xyz;
	float reach=max(.1,-beam.z);
	vec2 pane=foot.xy+beam.xy*((foot.z+1.08)/reach);
	pane+=beam.xy*(4.07/reach)*smoothstep(6.58,8.19,pane.y);
	vec2 uv=vec2(.5+pane.x*.1,1.-pane.y/18.);
	vec4 chapel=textureLod(abbey_glint,clamp(uv,vec2(0.),vec2(1.)),1.84+wash);
	float face=smoothstep(.41,.83,-beam.z)*smoothstep(.09,1.41,pane.y)*smoothstep(.14,1.6,foot.z);
	float rose=(1.-smoothstep(.62,1.64,length(pane-vec2(0.,5.59))))*(1.-daylight);
	reflection=mix(reflection,chapel.rgb*vec3(.92,.89,.8),face*chapel.a*.85);
	ice=mix(ice,reflection,.1+.62*fresnel);
	ice=mix(ice,vec3(.83,.918,.946),snow);
	ALBEDO=ice;
	NORMAL=normalize((VIEW_MATRIX*vec4(view_normal,0.)).xyz);
	ROUGHNESS=mix(.24,.89,snow);
	SPECULAR=.38;
	EMISSION=ice*(.06+.12*daylight)+light*vec3(.85,.754,.53)*daylight*(1.-storm)*(1.-snow);
	EMISSION+=(chapel.rgb+vec3(.24,.087,.014))*rose*face*chapel.a*(1.-snow)*.35;
}
