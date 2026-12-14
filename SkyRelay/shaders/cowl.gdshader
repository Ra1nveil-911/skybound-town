shader_type spatial;
render_mode cull_disabled;
varying vec3 local_point;
void vertex(){
	local_point=VERTEX;
}
void fragment(){
	if(local_point.z>-.79 && abs(local_point.x)<.5 && local_point.y>.22) discard;
	if(local_point.z<-.77 && local_point.y>.976 && abs(local_point.x)<.255) discard;
	ALBEDO=COLOR.rgb;
	ROUGHNESS=.67;
	EMISSION=.049*COLOR.rgb;
}
