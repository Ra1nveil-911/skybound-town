shader_type spatial;
render_mode cull_disabled;
varying vec3 point;
varying float up;
float grain(vec2 v) {
	vec3 k=fract(v.xyx*vec3(.1031,.103,.0973));
	k+=dot(k,k.yzx+33.33);
	return fract((k.x+k.y)*k.z);
}
float dab(vec2 p) {
	vec2 i=floor(p), f=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(grain(i),grain(i+vec2(1,0)),f.x),
		mix(grain(i+vec2(0,1)),grain(i+vec2(1,1)),f.x),f.y);
}
void vertex(){
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	up=clamp(NORMAL.y,0.,1.);
}
void fragment(){
	vec2 p=point.xz+vec2(.2,.49)*point.y;
	float hue=dab(p*.86)*.62+dab(p*4.1)*.24+dab(p*13.7)*.14;
	float seam=dab(vec2(p.x*.42+p.y*.16,point.y*3.1+1.34*hue));
	float accent=smoothstep(.37,.76,up*.59+hue*.6);
	vec3 cover=mix(vec3(.254,.353,.117),vec3(.746,.82,.833),smoothstep(22.,40.,point.y+8.*hue));
	vec3 rock=mix(COLOR.rgb,cover,accent*.57);
	ALBEDO=rock*(.82+.38*hue+.23*seam);
	EMISSION=rock*.112;
	ROUGHNESS=.94;
}
