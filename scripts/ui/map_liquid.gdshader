shader_type canvas_item;
render_mode unshaded;
// The sludge of the world map flows (decision 0044). MapGround's baked chunks are drawn a second
// time over the ground with this shader: their alpha says where the sludge lies as liquid
// (1 - pool). Inside it the painted surface is pulled about by two layers of slow noise so it
// churns, a rippling normal catches the sun in sick yellow-green glints, streaks of scum drift
// on the wind, and bands of light lap at the shores. Everywhere else it draws nothing.

uniform float flow_px = 6.0;         // how far the surface is pulled about (world pixels)
uniform float glint = 0.6;
uniform vec2 wind = vec2(7.0, 2.5);  // world pixels a second the scum drifts

varying vec2 world;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float ripple(vec2 p, float t) {
	return 0.6 * vnoise(p + vec2(t * 0.35, t * 0.12)) + 0.4 * vnoise(p * 2.1 + vec2(-t * 0.27, t * 0.31) + 7.7);
}

void vertex() {
	world = VERTEX;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	float liquid = 1.0 - base.a;
	if (liquid < 0.02) {
		COLOR = vec4(0.0);
	} else {
		float t = TIME;
		// The surface churns: the painting is pulled about inside the liquid.
		vec2 q = world / 34.0;
		vec2 pull = vec2(vnoise(q + vec2(t * 0.09, t * 0.04)), vnoise(q + vec2(5.2 - t * 0.06, 1.3 + t * 0.08))) - 0.5;
		vec2 px = TEXTURE_PIXEL_SIZE * 2.0;   // two texels a world pixel
		vec4 moved = texture(TEXTURE, UV + pull * flow_px * 2.0 * px);
		float inside = 1.0 - moved.a;
		vec3 col = mix(base.rgb, moved.rgb, smoothstep(0.3, 0.8, inside));
		// A rippling normal catches the sun (upper left) in glints.
		vec2 r = world / 13.0;
		float e = 0.15;
		float h0 = ripple(r, t);
		float hx = ripple(r + vec2(e, 0.0), t) - h0;
		float hy = ripple(r + vec2(0.0, e), t) - h0;
		vec3 nrm = normalize(vec3(-hx / e * 0.5, -hy / e * 0.5, 1.0));
		vec3 L = normalize(vec3(-0.5, -0.6, 0.62));
		vec3 H = normalize(L + vec3(0.0, 0.0, 1.0));
		float spec = pow(max(dot(nrm, H), 0.0), 70.0);
		col += vec3(0.8, 1.0, 0.4) * spec * glint * smoothstep(0.4, 0.9, liquid);
		// Darker troughs, lighter crests.
		col *= 0.88 + 0.24 * h0;
		// Streaks of scum drift on the wind.
		vec2 s = (world - wind * t) / vec2(60.0, 22.0);
		float scum = smoothstep(0.62, 0.8, vnoise(s) * 0.7 + vnoise(s * 3.1 + 2.0) * 0.3);
		col = mix(col, vec3(0.55, 0.7, 0.22), scum * 0.22 * liquid);
		// Light laps at the shores.
		float shore = smoothstep(0.04, 0.3, liquid) * (1.0 - smoothstep(0.45, 0.9, liquid));
		float band = 0.5 + 0.5 * sin(liquid * 16.0 - t * 1.7 + vnoise(world / 26.0) * 5.0);
		col += vec3(0.6, 0.85, 0.3) * shore * band * 0.2;
		COLOR = vec4(col, smoothstep(0.02, 0.22, liquid));
	}
}
