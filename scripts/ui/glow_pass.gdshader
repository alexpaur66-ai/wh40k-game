shader_type canvas_item;
render_mode blend_add, unshaded;

// The light a painted or rendered picture gives off (decision 0024): its own bright,
// saturated pixels (windows, fires, stained glass, warp lights, forges) drawn again on top
// of it, added, with a soft halo bled around them, breathing and flickering by place and
// time, so every lit window and brazier in a town or on the map is alive. Nothing is
// marked by hand: whatever the painter lit, glows. Drawn by a node that draws the same
// picture at the same place as the picture itself (TownScene's pieces, MapGlow).

uniform float strength = 1.0;
// How much the light bleeds out round its source (0 = none) and how far, in the
// picture's own pixels.
uniform float halo = 1.0;
uniform float radius_px = 5.0;
// How much it flickers (0 = steady) and how quickly.
uniform float flicker = 1.0;
uniform float speed = 1.0;
// Which light counts: brightness from `bright_lo` (none) to `bright_hi` (full), and
// saturation from `sat_lo` to `sat_hi`, so sunlit stone and white highlights stay dark.
uniform float bright_lo = 0.55;
uniform float bright_hi = 0.85;
uniform float sat_lo = 0.28;
uniform float sat_hi = 0.55;
uniform vec4 tint : source_color = vec4(1.0);

varying vec2 world;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float hot(vec4 c) {
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float sat = (mx - mn) / max(mx, 0.001);
	return smoothstep(bright_lo, bright_hi, mx) * smoothstep(sat_lo, sat_hi, sat) * c.a;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec3 light = c.rgb * hot(c);
	vec3 glow = vec3(0.0);
	if (halo > 0.0) {
		vec2 px = TEXTURE_PIXEL_SIZE * radius_px;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.785398 + 0.39;
			vec2 o = vec2(cos(a), sin(a)) * px;
			vec4 s1 = texture(TEXTURE, UV + o);
			vec4 s2 = texture(TEXTURE, UV + o * 2.3);
			glow += s1.rgb * hot(s1) + 0.55 * s2.rgb * hot(s2);
		}
		glow /= 12.4;
	}
	// A slow breath for each window-sized patch, and a quick flutter over it.
	vec2 cell = world / 16.0;
	float t = TIME * speed;
	float slow = vnoise(cell * 0.8 + vec2(t * 0.55, 3.1));
	float fast = vnoise(cell * 1.7 + vec2(7.3, t * 6.5));
	float f = mix(1.0, 0.5 + 0.65 * slow + 0.3 * (fast - 0.5), flicker);
	vec3 col = (light * 0.6 + glow * halo) * f * strength * tint.rgb;
	COLOR = vec4(col, 1.0);
}
