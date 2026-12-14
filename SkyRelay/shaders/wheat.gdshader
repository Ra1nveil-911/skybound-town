shader_type spatial;
render_mode cull_disabled;
void vertex(){
    vec2 p=VERTEX.xz;
    float wave=sin(dot(p,vec2(.94,.51))-TIME*2.3)+.45*sin(p.y*1.47-TIME*3.1);
    VERTEX.x+=.065*wave*smoothstep(.19,.49,COLOR.g);
}
void fragment(){
    ALBEDO=COLOR.rgb;
    ROUGHNESS=.94;
    EMISSION=COLOR.rgb*.058;
}
