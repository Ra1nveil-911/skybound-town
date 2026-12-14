shader_type spatial;
render_mode cull_disabled;
uniform float daylight=1.;
uniform vec3 door;
varying vec3 offset;
varying float up;

void vertex(){
	offset=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-door;
	up=(MODEL_NORMAL_MATRIX*NORMAL).y;
}

void fragment(){
	vec3 paint=COLOR.rgb;
	float patina=.32*sin(offset.x*4.1+offset.y)+.35*sin(offset.z*5.4)+.33*sin(offset.y*11.3-offset.x*8.2);
	float cap=smoothstep(.32,.71,up+.13*patina)*smoothstep(.51,2.5,offset.y);
	float blue=smoothstep(.015,.119,paint.b-paint.r);
	float colored=step(1.75,offset.y)*(1.-smoothstep(6.4,7.05,offset.y));
	float stained=colored*smoothstep(.024,.17,abs(paint.b-paint.r))*(1.-smoothstep(.38,.56,up));
	float rose=1.-smoothstep(1.14,1.39,length(vec3(offset.x+.96,offset.y-5.6,offset.z+.46)));
	vec3 stone=mix(paint,vec3(.798,.892,.927)+.035*patina,cap*(.65+.31*blue));
	ALBEDO=stone;
	ROUGHNESS=.83;
	EMISSION=(.055+.07*daylight)*paint+(1.-daylight)*(paint+vec3(.23,.091,.026))*max(.092*stained,rose*.96);
}
