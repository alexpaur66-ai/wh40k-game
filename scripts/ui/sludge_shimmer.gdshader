shader_type canvas_item;
render_mode blend_add, unshaded;

// Light crawling over the toxic sludge on the world map (decision 0024): two layers of slow
// noise drifting against each other leave thin bright veins where they meet, like light on
// a moving, oily surface. Drawn over each sludge hex as a fan whose vertex alpha is 1 at the
// centre and 0 at the corners, so it fades before the hex's edge (MapLife.draw_water).

uniform vec4 col : source_color = vec4(0.62, 0.95, 0.35, 1.0);
uniform float strength = 0.6;
uniform float scale = 26.0;     // world pixels per noise cell
uniform float speed = 0.22;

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

void vertex() {
	world = VERTEX;
}

void fragment() {
	vec2 p = world / scale;
	float t = TIME * speed;
	float a = vnoise(p + vec2(t, t * 0.6));
	float b = vnoise(p * 1.7 + vec2(-t * 0.8, t * 0.45) + 4.0);
	// Thin veins where the two layers cross the middle, a slow swell under them.
	float vein = 1.0 - smoothstep(0.0, 0.09, abs(a - b));
	float swell = 0.35 + 0.65 * vnoise(p * 0.45 + vec2(t * 0.3, -t * 0.2));
	float k = vein * swell * COLOR.a;
	COLOR = vec4(col.rgb * k * strength, 1.0);
}
