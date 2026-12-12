shader_type canvas_item;

// The fabric of a stronghold town on its ground (decision 0052): the paved court at the
// foot of every building that stands, the streets that run from each court to the main
// road, the lanes between neighbouring courts, the soft shadow round each building's foot
// and the pools of light under the town's lamps. Drawn once over the painted ground
// (TownGround), under everything that stands on it.
//
// Each pixel is traced back to the ground through the town camera (as cloud_shadow.gdshader
// does), so the paving is laid in metres and shrinks into the distance as the buildings
// do. The shapes are a union of rounded segments and ellipses (TownFabric sets them); a
// street being laid grows from its start by `laid`. The paving takes the light of the
// painted ground under it (its firelight pools, the shade under the keep, the clouds'
// shadows), read from the screen.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;

const float FOCAL = 1333.3333;
const float PITCH = 0.21816616;
const float CAM_Z = 24.0;
const int MAX_SEGS = 32;
const int MAX_COURTS = 20;
const int MAX_SHADES = 20;
const int MAX_LAMPS = 32;

// Streets: a (xy) to b (zw) in metres; seg_w: x half width, y how much is laid (0..1).
uniform int seg_count = 0;
uniform vec4 segs[MAX_SEGS];
uniform vec4 seg_w[MAX_SEGS];
// Courts: centre (xy) and radii (zw) in metres; court_k: how far each has spread (0..1).
uniform int court_count = 0;
uniform vec4 courts[MAX_COURTS];
uniform float court_k[MAX_COURTS];
// Shadows round the buildings' feet: centre (xy), radii (zw), and how dark (shade_k).
uniform int shade_count = 0;
uniform vec4 shades[MAX_SHADES];
uniform float shade_k[MAX_SHADES];
// Lamps: where (xy), how far their light falls (z, metres) and how bright (w).
uniform int lamp_count = 0;
uniform vec4 lamps[MAX_LAMPS];
uniform vec4 lamp_col : source_color = vec4(1.0, 0.7, 0.4, 1.0);

// The faction's paving. style: 0 flagstones in courses, 1 great plates with seams and
// bolts, 2 riveted iron deck plates with rust and mud, 3 black slabs split by glowing cracks.
uniform float style = 0.0;
uniform vec4 stone_a : source_color = vec4(0.72, 0.55, 0.38, 1.0);
uniform vec4 stone_b : source_color = vec4(0.6, 0.44, 0.3, 1.0);
uniform vec4 grout : source_color = vec4(0.25, 0.17, 0.11, 1.0);
uniform vec4 kerb : source_color = vec4(0.78, 0.62, 0.44, 1.0);
uniform vec4 crack : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec2 slab = vec2(1.3, 0.8);
uniform float kerb_w = 0.42;
// Yellow and black stripes on the kerbs (Orks).
uniform float hazard = 0.0;
// How ragged the paving's edge is, in metres.
uniform float ragged = 0.15;
// How bright the painted ground is on average here, so the paving takes its light from it.
uniform float ref_luma = 0.4;
// How much of the painted ground shows through the paving.
uniform float keep_ground = 0.3;
// The scene's top-left in this node's coordinates (it moves when the town shakes).
uniform vec2 origin = vec2(0.0);

varying vec2 local;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.13 + 7.1) * 0.3 + vnoise(p * 4.7 + 3.3) * 0.15;
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

void vertex() {
	local = VERTEX - origin;
}

// Slabs laid in courses: the distance to the nearest joint (metres) and an id per slab.
void courses(vec2 p, vec2 size, out float edge, out float id) {
	float row = floor(p.y / size.y);
	float off = hash12(vec2(row, 3.7)) * size.x;
	float w = size.x * (0.75 + 0.5 * hash12(vec2(row, 9.1)));
	float col = floor((p.x + off) / w);
	vec2 f = vec2(fract((p.x + off) / w), fract(p.y / size.y));
	vec2 dm = min(f, 1.0 - f) * vec2(w, size.y);
	edge = min(dm.x, dm.y);
	id = hash12(vec2(col, row) + 0.37);
}

// Irregular slabs (cells round scattered points): the distance to the nearest joint and an id.
void cells(vec2 p, out float edge, out float id) {
	vec2 g = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 best = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 o = vec2(float(i), float(j));
			vec2 r = o + hash22(g + o) * 0.85 - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				best = g + o;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	edge = (sqrt(d2) - sqrt(d1)) * 0.5;
	id = hash12(best);
}

void fragment() {
	vec2 sp = local;
	float xc = (sp.x - 800.0) / FOCAL;
	float yc = (450.0 - sp.y) / FOCAL;
	float dz = yc * cos(PITCH) - sin(PITCH);
	if (dz > -0.004) {
		discard;
	}
	float t = CAM_Z / -dz;
	vec2 p = vec2(t * xc, t * (yc * sin(PITCH) + cos(PITCH)));
	// Metres a pixel spans here, for soft edges that stay one pixel wide.
	float fw = max(length(vec2(dFdx(p.y), dFdy(p.y))), 0.004) * 1.2;

	// The paved shape: courts and streets melted together where they meet.
	float d = 1e4;
	for (int i = 0; i < MAX_COURTS; i++) {
		if (i >= court_count) break;
		float k = court_k[i];
		if (k <= 0.001) continue;
		vec4 c = courts[i];
		vec2 r = c.zw * k;
		vec2 q = (p - c.xy) / r;
		d = smin(d, (length(q) - 1.0) * min(r.x, r.y), 1.6);
	}
	for (int i = 0; i < MAX_SEGS; i++) {
		if (i >= seg_count) break;
		vec4 w = seg_w[i];
		if (w.y <= 0.001) continue;
		vec2 a = segs[i].xy;
		vec2 ba = segs[i].zw - a;
		vec2 pa = p - a;
		float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, w.y);
		d = smin(d, length(pa - ba * h) - w.x, 1.2);
	}
	d += (fbm(p * 0.9) - 0.5) * ragged * 2.0;

	float inside = 1.0 - smoothstep(-fw, fw, d);
	// A band of trodden dust round the paving.
	float ring = (1.0 - smoothstep(0.0, 1.4, d)) * step(0.0, d) * 0.5;

	vec3 g = texture(screen_tex, SCREEN_UV).rgb;
	float lr = clamp(pow(luma(g) / max(ref_luma, 0.02), 0.8), 0.3, 1.65);

	vec3 pave = g;
	if (inside > 0.0) {
		float edge;
		float id;
		vec2 size = slab;
		if (style > 2.5) {
			cells(p / size.x, edge, id);
			edge *= size.x;
		} else {
			courses(p, size, edge, id);
		}
		float gw = style > 1.5 ? 0.035 : 0.05;
		// Joints thinner than a pixel fade out instead of shimmering.
		float joint = (1.0 - smoothstep(gw - fw * 0.5, gw + fw * 0.5, edge)) * clamp(gw * 2.5 / fw, 0.0, 1.0);
		vec3 st = mix(stone_a.rgb, stone_b.rgb, id);
		st *= 0.86 + 0.28 * hash12(vec2(id * 91.0, 2.0));
		// Wear: lighter, smoothed slabs where feet go, dark grime in the hollows.
		float n = fbm(p * 1.7);
		st *= 0.82 + 0.36 * n;
		// A bevel on each slab: its far edge lit, its near edge in shade.
		float bevel = smoothstep(0.0, 0.18, edge);
		st *= mix(0.78, 1.0, bevel);
		if (style > 0.5 && style < 1.5) {
			// Bolts at the plates' corners.
			vec2 cp = fract(p / size + 0.5) - 0.5;
			float bolt = 1.0 - smoothstep(0.035, 0.035 + fw / size.x, length(abs(cp * size) - size * 0.5 + 0.18));
			st = mix(st, kerb.rgb * 1.1, bolt * 0.8);
		} else if (style > 1.5 && style < 2.5) {
			// Rivets along the plates' edges, and rust and mud over them.
			float riv = (1.0 - smoothstep(0.03, 0.03 + fw, abs(edge - 0.12))) * step(0.5, fract((p.x + p.y) / 0.3));
			st = mix(st, st * 1.45, riv * 0.7);
			float rust = smoothstep(0.55, 0.8, fbm(p * 0.6 + 4.0));
			st = mix(st, vec3(0.45, 0.2, 0.08), rust * 0.55);
			float mud = smoothstep(0.6, 0.85, fbm(p * 0.35 + 11.0));
			st = mix(st, grout.rgb * 1.3, mud * 0.6);
		}
		vec3 jc = grout.rgb;
		st = mix(st, jc, joint);
		st *= lr;
		pave = mix(st, g * (0.75 + 0.5 * n), keep_ground);
		if (style > 2.5) {
			// The cracks between the slabs smoulder.
			float pulse = 0.65 + 0.35 * sin(TIME * 1.7 + id * 6.28 + p.x * 0.3);
			pave += crack.rgb * joint * pulse * (0.6 + 0.6 * vnoise(p * 2.0 + TIME * 0.3));
		}
		// The kerb: a band of long stones at the edge, a shade darker than the slabs, with a
		// dark line where it meets the ground; the Orks paint theirs in hazard stripes.
		float kb = smoothstep(-kerb_w - fw, -kerb_w + fw, d);
		vec3 kc = kerb.rgb * lr * (0.88 + 0.24 * vnoise(p * 3.0));
		if (hazard > 0.5) {
			float s = step(0.5, fract((p.x + p.y) / 1.1));
			kc = mix(vec3(0.08, 0.07, 0.06), vec3(0.62, 0.46, 0.1), s) * lr * (0.8 + 0.3 * vnoise(p * 2.0));
		}
		kc = mix(kc, g, keep_ground);
		kc *= mix(1.0, 0.6, smoothstep(-fw * 3.0, 0.0, d));
		pave = mix(pave, kc, kb * 0.85);
	}
	vec3 col = mix(g * (1.0 - ring * 0.45), pave, inside);

	float sh = 0.0;
	for (int i = 0; i < MAX_SHADES; i++) {
		if (i >= shade_count) break;
		vec4 s = shades[i];
		float r = length((p - s.xy) / s.zw);
		sh = max(sh, (1.0 - smoothstep(0.45, 1.0, r)) * shade_k[i]);
	}
	col *= 1.0 - sh;

	float pool = 0.0;
	for (int i = 0; i < MAX_LAMPS; i++) {
		if (i >= lamp_count) break;
		vec4 l = lamps[i];
		float r = length(p - l.xy) / l.z;
		float f = 0.86 + 0.14 * sin(TIME * (5.0 + float(i) * 0.7) + float(i) * 2.1);
		pool += pow(max(0.0, 1.0 - r), 2.0) * l.w * f;
	}
	col += lamp_col.rgb * pool * (0.3 + 0.4 * luma(col));

	float a = clamp(inside + ring * 2.0 + sh * 3.0 + pool * 6.0, 0.0, 1.0);
	COLOR = vec4(col, a);
}
