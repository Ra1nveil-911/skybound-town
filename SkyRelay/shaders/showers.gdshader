shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float seconds;
uniform float strength;
uniform float daylight;
varying float alpha;
void vertex() {
	vec3 base=MODEL_MATRIX[3].xyz;
	float phase=fract(seconds*.93+INSTANCE_CUSTOM.x);
	float snow=step(29.,base.y)*step(base.z,-112.);
	float shift=fract(seconds*.189+INSTANCE_CUSTOM.x);
	float travel=mix(phase,shift,snow);
	vec3 drop=vec3(1.41*travel+snow*sin(shift*9.+base.x),8.-travel*16.,0.);
	vec3 root=base+drop;
	vec3 right=INV_VIEW_MATRIX[0].xyz;
	vec3 tip=mix(vec3(-.038,.37,0.),vec3(0.,.047,0.),snow);
	vec3 p=root+right*(VERTEX.x*mix(.014,.047,snow))+tip*VERTEX.y;
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
	alpha=smoothstep(1.1,3.,distance(root,CAMERA_POSITION_WORLD))*(1.-smoothstep(.83,1.,travel))*strength;
}
void fragment() {
	ALBEDO=vec3(.69,.851,.96)*(.58+.42*daylight);
	ALPHA=.49*alpha;
}
