shader_type spatial;
render_mode cull_disabled;
uniform bool village = false;
uniform sampler2D trails : filter_linear_mipmap, repeat_disable;
uniform sampler2D farm : filter_linear_mipmap, repeat_disable;
uniform sampler2D limestone : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world_point;
varying float incline;
varying vec3 world_normal;

float hash(vec2 p) {
	vec3 h = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}
float noise(vec2 p) {
	vec2 c = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(c), hash(c + vec2(1,0)), f.x),
		mix(hash(c+vec2(0,1)), hash(c+vec2(1,1)), f.x), f.y);
}
void vertex() {
	world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	incline=1.0-abs(NORMAL.y);
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}
void fragment() {
	vec2 p = world_point.xz;
	float swath = noise(p*.32)*.5 + noise(p*.89)*.27 + noise(p*3.7)*.13 + noise(p*14.)*.1;
	float broken=noise(p*.125+swath)*.6+noise(p*.541)*.4;
	vec3 lawn = mix(vec3(.134,.277,.102),vec3(.39,.53,.162),.68*swath+.32*broken);
	float boundary = length((p+vec2(2,1))/vec2(40.,29.));
	vec3 base = village ? lawn : mix(lawn,COLOR.rgb,smoothstep(1.01,1.65,boundary));
	if (!village) {
		float h=world_point.y;
		float rock=smoothstep(.08,.34,incline)*smoothstep(2.,12.,h);
		float stratum=h*.93+noise(p*.184)*1.28+.43*sin(dot(p,vec2(.68,.39)))+.066*swath;
		float band=.41*noise(vec2(p.x-p.y*.68,stratum*.96))+.4*noise(vec2(.27*p.x+.19*p.y,stratum*.28))+.19*smoothstep(.1,.86,sin(stratum*1.9+swath*3.78));
		float grain=noise(vec2(p.x+p.y*.38,h)*2.4)*.13;
		vec3 granite=mix(vec3(.194,.167,.183),vec3(.531,.408,.32),.13+.47*band+.23*swath+grain);
		granite*=.86+.23*noise(p*.172+vec2(0.,h*.254));
		granite=mix(granite,vec3(.49,.616,.684),smoothstep(32.,63.,h+4.*swath)*.85);
		vec2 wall=vec2(p.x+p.y*.775,h);
		float fracture=noise(wall*vec2(.535,.33)+vec2(.3,.141)*band);
		float spine=fract(h*.37+noise(wall*.27)*1.36+noise(p*.099)*1.33+.08*p.x+.12*band+.04*swath);
		float shelf=smoothstep(.71,.988,spine)*smoothstep(.27,.56,fracture);
		float fissure=1.-smoothstep(.015,.12,spine);
		float slope=1.-abs(normalize(world_normal).y);
		float overcast=smoothstep(1.,19.,h);
		float mineral=smoothstep(.074,.46,slope+.28*(broken-.53)+.1*(band-.42))*overcast;
		float cirque=1.-smoothstep(.95,1.48,length((p-vec2(-55.,-146.))/vec2(34.,19.5)));
		float winter=smoothstep(30.,44.,h+cirque*12.5+4.3*(broken-.5)+2.6*(swath-.5));
		granite=mix(granite,vec3(.17,.231,.314)+vec3(.19,.23,.26)*band,winter*.91);
		granite*=.74+.32*fracture+.18*shelf-.089*fissure+.15*swath;
		base=mix(base,granite,clamp(.93*mineral+.19*rock,0.,1.));
		vec3 snow=mix(vec3(.468,.653,.811),vec3(.948,.955,.943),.57*broken+.39*swath+.17*shelf);
		float coverage=1.-smoothstep(.16,.56,slope-.16*(swath-.44)-shelf*.21);
		float scree=cirque*smoothstep(.26,.68,slope);
		float ledge=smoothstep(.38,.67,fracture+.27*(swath-.5)+.13*(broken-.5));
		coverage=max(coverage,scree*ledge*(.07+.33*shelf+.19*band));
		base*=1.+scree*(.39*(fracture-.55)+.23*(band-.4)-.16*fissure);
		base=mix(base,snow,winter*coverage);
		// Small warm and cool patches link the meadow to the foothills.
		float sunpatch=broken+.18*(swath-.5)+.13*noise(p*3.6);
		vec3 turf=mix(vec3(.103,.243,.117),vec3(.457,.555,.163),smoothstep(.154,.939,sunpatch));
		base=mix(base,turf,.43*(1.-winter)*(1.-mineral)*smoothstep(.1,5.5,h));
		base*=.87+.22*noise(p*vec2(.42,.76)+vec2(.01,h*.82))+.092*noise(wall*7.4);
		float coast=1.-smoothstep(-1.84,-.21,h+.58*(broken-.5));
		vec3 sand=mix(vec3(.35,.256,.174),vec3(.852,.658,.371),smoothstep(-3.07,-2.28,h+.21*swath));
		base=mix(base,sand*(.74+.35*swath+.098*grain),coast);
	}
	vec2 road_uv = p/384. + .5;
	float cover = texture(trails,road_uv).r;
	vec2 harvest=texture(farm,(p-vec2(-22.,40.))/72.).rg;
	cover=max(cover,harvest.r);
	float furrow=.5+.5*sin(18.37*(p.y-.44*sin(.37*p.x)));
	base=mix(base,vec3(.62,.353,.082)*(.74+.21*furrow+.34*broken),harvest.g);
	vec3 tile = texture(limestone, mat2(vec2(.97,.24),vec2(-.24,.97))*p/vec2(6.9,5.6)).rgb;
	float edge = smoothstep(.29,.66,cover + (swath-.5)*.59 + (tile.b-.73)*.34);
	vec3 path = mix(vec3(.186,.12,.059),vec3(.74,.505,.265)*tile.r, tile.g);
	float alpine=smoothstep(24.,36.,world_point.y);
	path=mix(path,vec3(.293,.257,.238)+tile.r*tile.g*vec3(.41,.373,.332),alpine);
	path=mix(path,vec3(.765,.86,.9),alpine*(1.-smoothstep(.31,.94,cover))*.88);
	float outskirts=smoothstep(21.,36.,length(p))*(1.-alpine);
	float grit=noise(p*19.);
	vec3 pale=vec3(.89,.698,.431)*(.58+.43*tile.r+.16*grit);
	vec3 joint=mix(vec3(.292,.201,.117),vec3(.42,.37,.154),swath);
	float rim=1.-smoothstep(.42,.93,cover);
	path=mix(path,mix(joint,pale,smoothstep(.05,.81,tile.g))*(1.-.17*rim),outskirts);
	base=mix(base,joint*(.88+.24*grit),outskirts*smoothstep(.062,.44,cover)*.67);
	path *= .88+.22*noise(p*1.47);
	ALBEDO = mix(base * (.87 + .25*swath),path,edge);
	ROUGHNESS = .98;
}
