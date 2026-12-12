shader_type canvas_item;
render_mode unshaded;
// High clouds over the world map (decision 0044): thin wisps of ash cloud drifting with the wind
// far above the land. They are nearer the eye than the ground, so they slide past faster when
// the view pans (`parallax`), and their shadows lie on the land below and to the right
// (map_fog.gdshader draws the same field from the sun). A faint warm haze hangs over the top of
// the view, the far side of the land. MapClouds draws one rectangle over the view.

uniform vec2 cam = vec2(0.0);                     // the middle of the view (world)
uniform float parallax = 0.35;                    // how much nearer the eye the clouds are
uniform float alpha = 0.2;                        // how thick the thickest wisp is
uniform float haze = 0.07;                        // the haze at the top of the view
uniform vec4 tint : source_color = vec4(0.66, 0.61, 0.56, 1.0);
uniform vec4 haze_col : source_color = vec4(0.62, 0.52, 0.4, 1.0);
uniform float cloud_scale = 640.0;
uniform vec2 cloud_wind = vec2(8.0, 2.6);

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

float fbm3(vec2 p) {
	return (0.5 * vnoise(p) + 0.25 * vnoise(p * 2.03 + 17.1) + 0.125 * vnoise(p * 4.1 + 3.7)) / 0.875;
}

float cloud_field(vec2 q, float t) {
	vec2 u = (q - cloud_wind * t) / cloud_scale;
	float a = fbm3(u + vec2(1.7, 9.2));
	float b = fbm3(u * 2.3 + vec2(4.1, 0.6 - t * 0.004));
	return smoothstep(0.5, 0.74, a * 0.75 + b * 0.35);
}

void vertex() {
	world = VERTEX;
}

void fragment() {
	float t = TIME;
	vec2 q = cam + (world - cam) / (1.0 + parallax);
	float c = cloud_field(q, t);
	// Wisps: torn by finer noise, lit a little on their upper left.
	float tear = vnoise((q - cloud_wind * t * 1.3) / 90.0);
	float wisp = c * smoothstep(0.25, 0.75, tear * 0.6 + c * 0.6);
	float lit = cloud_field(q + vec2(-40.0, -30.0), t);
	vec3 col = tint.rgb * (0.82 + 0.3 * clamp(c - lit * 0.5 + 0.3, 0.0, 1.0));
	float a = wisp * alpha;
	float hz = (1.0 - smoothstep(0.0, 0.55, SCREEN_UV.y)) * haze;
	float a2 = a + hz * (1.0 - a);
	vec3 out_col = (col * a + haze_col.rgb * hz * (1.0 - a)) / max(a2, 1e-4);
	COLOR = vec4(out_col, a2);
}
