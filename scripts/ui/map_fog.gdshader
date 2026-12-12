shader_type canvas_item;
// The fog of the world map (decision 0025), one quad over the whole map and far past it:
//   - land never explored lies under drifting ash smoke; the smoke's edge is soft and ragged,
//     breathes slowly, and is lit a little paler where it billows over the known land;
//   - land explored but out of sight lies under a cold, thin veil.
// MapGround writes `state` (one texel per hex: r = explored, g = in sight) when what the
// viewer knows changes; the smoke drifts by itself. It is fully opaque up to the border and
// feathers inward over the known land; relief, places and heroes are drawn only on explored
// hexes, so the wandering edge can uncover a little bare ground but never what stands on it.
// The high clouds' shadows (decision 0044) sweep over the known land with the wind: the cloud
// field is the one MapClouds draws in the sky (map_clouds.gdshader), seen from the sun, so each
// shadow lies below and to the right of its cloud.

uniform sampler2D state : filter_nearest;
uniform sampler2D state_prev : filter_nearest;   // the state before the last change
uniform float reveal = 1.0;                      // 0..1 from state_prev to state
uniform sampler2D smoke : repeat_enable, filter_linear_mipmap;
uniform ivec2 dims = ivec2(1, 1);
uniform float hex_size = 34.0;
uniform float smoke_world = 460.0;
uniform vec4 shroud_dark : source_color = vec4(0.075, 0.064, 0.055, 1.0);
uniform vec4 shroud_lit : source_color = vec4(0.36, 0.33, 0.31, 1.0);
uniform vec4 veil : source_color = vec4(0.05, 0.05, 0.10, 1.0);
uniform float veil_alpha = 0.40;
uniform sampler2D shroud_paint : repeat_enable, filter_linear_mipmap;   // a painted shroud, when there is one
uniform bool use_paint = false;
uniform float cloud_shadow = 0.2;                 // how dark a cloud's shadow is
uniform float cloud_scale = 640.0;                // world pixels of a cloud
uniform vec2 cloud_wind = vec2(8.0, 2.6);         // world pixels a second the clouds drift
uniform vec2 cloud_off = vec2(-130.0, -84.0);     // where the cloud is, seen from its shadow

const float SQRT3 = 1.7320508;
const vec2 DIRS[7] = {vec2(0.0, 0.0), vec2(1.0, 0.0), vec2(1.0, -1.0), vec2(0.0, -1.0), vec2(-1.0, 0.0), vec2(-1.0, 1.0), vec2(0.0, 1.0)};

varying vec2 world;

void vertex() {
	world = VERTEX;
}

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

vec2 axial_round(vec2 qr) {
	vec3 c = vec3(qr.x, qr.y, -qr.x - qr.y);
	vec3 r = round(c);
	vec3 d = abs(r - c);
	if (d.x > d.y && d.x > d.z) {
		r.x = -r.y - r.z;
	} else if (d.y > d.z) {
		r.y = -r.x - r.z;
	}
	return r.xy;
}

// The high clouds over a ground point (MapClouds draws the same field): 0 clear .. 1 thick.
float cloud_field(vec2 q, float t) {
	vec2 u = (q - cloud_wind * t) / cloud_scale;
	float a = fbm3(u + vec2(1.7, 9.2));
	float b = fbm3(u * 2.3 + vec2(4.1, 0.6 - t * 0.004));
	return smoothstep(0.5, 0.74, a * 0.75 + b * 0.35);
}

void fragment() {
	vec2 p = world;
	float t = TIME;
	// The edge wanders with the wind.
	vec2 n = vec2(fbm3(p / 78.0 + vec2(t * 0.035, 0.0)), fbm3(p / 78.0 + vec2(5.2, t * 0.03))) - 0.5;
	vec2 w = p + n * 1.15 * hex_size;
	vec2 qr = vec2((SQRT3 / 3.0 * w.x - w.y / 3.0) / hex_size, (2.0 / 3.0 * w.y) / hex_size);
	vec2 a0 = axial_round(qr);
	vec2 now = vec2(0.0);    // explored, in sight: as they are now
	vec2 was = vec2(0.0);    // as they were before the last change
	float ws = 0.0;
	for (int i = 0; i < 7; i++) {
		vec2 a = a0 + DIRS[i];
		int r = int(a.y);
		ivec2 c = ivec2(int(a.x) + (r - (r & 1)) / 2, r);
		vec2 centre = vec2(hex_size * SQRT3 * (a.x + a.y * 0.5), hex_size * 1.5 * a.y);
		float d = length(w - centre) / hex_size;
		float g = exp(-d * d / 0.62);
		if (c.x >= 0 && c.y >= 0 && c.x < dims.x && c.y < dims.y) {
			now += texelFetch(state, c, 0).rg * g;
			was += texelFetch(state_prev, c, 0).rg * g;
		}
		ws += g;
	}
	now /= ws;
	was /= ws;
	// A change burns through the smoke in ragged holes rather than fading it evenly.
	float burn = fbm3(p / 46.0 + vec2(3.3, t * 0.05));
	float k = smoothstep(burn - 0.18, burn + 0.18, reveal * 1.36 - 0.18);
	float e = mix(was.x, now.x, k);
	float s = mix(was.y, now.y, k);
	// Fully opaque up to the edge of the explored land, feathering inward from there.
	float fog = 1.0 - smoothstep(0.5, 0.97, e);
	float dim = (1.0 - smoothstep(0.42, 0.9, s)) * (1.0 - fog);
	// Two layers of smoke drifting at different speeds; billows paler toward the edge.
	vec2 uv = p / smoke_world;
	float s1 = texture(smoke, uv + vec2(t * 0.0060, t * 0.0021)).r;
	float s2 = texture(smoke, uv * 0.57 + vec2(0.37 - t * 0.0042, 0.11 + t * 0.0030)).g;
	float puff = fbm3(p / 140.0 + vec2(t * 0.02, -t * 0.012));
	float body = clamp(s1 * s2 * 2.6 + (puff - 0.5) * 0.5, 0.0, 1.0);
	float edge = smoothstep(0.0, 0.5, e) * (1.0 - smoothstep(0.55, 0.95, e));
	vec3 smoke_col = mix(shroud_dark.rgb, shroud_lit.rgb, clamp(body * 0.75 + edge * 0.55 * puff, 0.0, 1.0));
	if (use_paint) {
		vec3 pc = texture(shroud_paint, uv * 0.9 + vec2(t * 0.0035, t * 0.0012)).rgb;
		smoke_col = mix(smoke_col, pc * (0.55 + 0.8 * body) + shroud_lit.rgb * edge * puff * 0.3, 0.75);
	}
	float a = fog + dim * veil_alpha;
	vec3 col = mix(veil.rgb, smoke_col, fog / max(a, 1e-4));
	// The clouds' shadows darken the known land and all that stands on it.
	float cs = cloud_field(p + cloud_off, t) * cloud_shadow * (1.0 - fog);
	float a2 = a + (1.0 - a) * cs;
	col = col * a / max(a2, 1e-4);
	COLOR = vec4(col, clamp(a2, 0.0, 1.0));
}
