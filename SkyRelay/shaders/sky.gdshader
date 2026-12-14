shader_type sky;

uniform vec3 zenith : source_color = vec3(.22, .55, .84);
uniform vec3 horizon : source_color = vec3(.98, .91, .79);
uniform vec3 clouds : source_color = vec3(1., .99, .94);
uniform vec3 sun_vector = vec3(.3, .74, -.56);
uniform float daylight = 1.0;
uniform float clock_seconds = 0.0;
uniform float storm = 0.0;

float hash(vec2 p) {
	vec3 h = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1,0)), f.x),
		mix(hash(cell + vec2(0,1)), hash(cell + vec2(1,1)), f.x), f.y);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float up = max(d.y, 0.0);
	vec3 color = mix(horizon, zenith, pow(up, .49));
	float sun = clamp(dot(d, sun_vector), 0., 1.);
	color += vec3(1., .82, .55) * (pow(sun, 17.) * .23 + smoothstep(.9986,.9992,sun)*1.4)*daylight;
	float moon = clamp(dot(d, -sun_vector), 0., 1.);
	color += vec3(.75,.86,1.) * (pow(moon, 38.)*.18+smoothstep(.9990,.9995,moon)) * (1.-daylight);
	vec2 uv = d.xz / max(.065, up+.055);
	vec2 uv_cloud = uv * 2.15 + vec2(clock_seconds * .006, clock_seconds * .002);
	float a = noise(uv_cloud) * .62 + noise(uv_cloud * 2.7) * .26 + noise(uv_cloud * 6.1) * .12;
	float cover = smoothstep(.515,.61,a) * smoothstep(.025, .22,up);
	color = mix(color, clouds * (.84 + .26*smoothstep(.48,.76,a)), cover * .86);
	vec2 star = vec2(atan(d.z,d.x), asin(clamp(d.y,-1.,1.))) * 88.0;
	vec2 seed = floor(star);
	float speck = step(.985, hash(seed)) * (1.0 - smoothstep(.021,.085,length(fract(star)-.5)));
	color += vec3(.94,.98,1.) * speck * (1.-daylight) * smoothstep(.02,.35, up);
	vec2 drift=uv_cloud+vec2(clock_seconds*.056,0.);
	float front=noise(drift)*.53+noise(drift*2.6)*.31+noise(drift*5.)*.16;
	vec3 squall=mix(vec3(.049,.096,.16),vec3(.42,.55,.59),smoothstep(.25,.76,front));
	squall=mix(horizon*.82,squall,smoothstep(.0,.46,up));
	COLOR=mix(color,squall*(.53+daylight*.47),storm*.92);
}
