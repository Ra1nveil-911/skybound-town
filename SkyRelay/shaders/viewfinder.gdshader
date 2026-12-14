shader_type canvas_item;
void fragment(){
	vec2 screen=1./SCREEN_PIXEL_SIZE;
	vec2 p=(SCREEN_UV-.5)*screen/min(screen.y,screen.x*0.5625);
	float d=length(p);
	float mask=smoothstep(.337,.360,d);
	float edge=1.-smoothstep(.001,.003,abs(d-.359));
	float ring=1.-smoothstep(.001,.003,abs(d-.368));
	vec2 q=abs(p);
	float reticle=(1.-smoothstep(.00065,.0016,min(q.x,q.y)))*smoothstep(.012,.016,d)*(1.-smoothstep(.03,.033,d));
	float line=max(max(edge,ring),reticle);
	COLOR=vec4(mix(vec3(.022,.064,.087),vec3(.99,.82,.43),line),max(mask*.96,line*.88));
}
